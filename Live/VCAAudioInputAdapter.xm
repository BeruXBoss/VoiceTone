#import <Foundation/Foundation.h>
#import <AudioToolbox/AudioToolbox.h>
#import <AudioUnit/AudioUnit.h>
#import <AVFoundation/AVFoundation.h>
#import <os/log.h>
#import <dlfcn.h>
#import <substrate.h>
#import "VoiceTone/Audio/VCAAudioPipeline.h"
#import "VoiceTone/Audio/VCARingBuffer.h"
#import "VoiceTone/ModelManager/VCAModelManager.h"
#import "Tweak/VoiceSettings.h"
#include <atomic>
#include <cstdint>
#include <cstring>

namespace {
using AudioUnitRenderFn = OSStatus (*)(AudioUnit,
                                       AudioUnitRenderActionFlags *,
                                       const AudioTimeStamp *,
                                       UInt32,
                                       UInt32,
                                       AudioBufferList *);

static AudioUnitRenderFn gOriginalAudioUnitRender = nullptr;
static dispatch_source_t gLogTimer = nil;
static VCAAudioPipeline *gPipeline = nil;
static VCARingBuffer *gInputRing = nil;
static VCARingBuffer *gOutputRing = nil;
static std::atomic<bool> gLiveEnabled{false};
static std::atomic<bool> gEngineReady{false};
static std::atomic<bool> gModelValid{false};
static NSString *gLoadedModelPath = nil;
static NSString *gLoadedF0Method = nil;
static std::atomic<uint64_t> gRenderCount{0};
static std::atomic<uint32_t> gLastFrames{0};
static std::atomic<uint32_t> gLastBufferCount{0};
static std::atomic<uint32_t> gLastChannels{0};
static std::atomic<uint32_t> gLastBytes{0};
static int gSettingsObserverToken = 0;

static void VCAReloadAndApplyLiveSettings(void);

static void VCAPreferencesChanged(CFNotificationCenterRef,
                                  void *,
                                  CFStringRef,
                                  const void *,
                                  CFDictionaryRef) {
    VCAReloadAndApplyLiveSettings();
}

static void VCASetSharedLiveState(NSString *state) {
    NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:VoiceTonePreferencesDomain];
    [defaults setObject:state forKey:@"rvcEngineState"];
}

static NSString *VCAFindDependency(NSString *modelPath, NSArray<NSString *> *needles) {
    NSString *directory = modelPath.stringByDeletingLastPathComponent;
    NSDirectoryEnumerator *enumerator =
        [NSFileManager.defaultManager enumeratorAtURL:[NSURL fileURLWithPath:directory]
                          includingPropertiesForKeys:nil
                                             options:NSDirectoryEnumerationSkipsHiddenFiles
                                        errorHandler:nil];
    for (NSURL *file in enumerator) {
        NSString *name = file.lastPathComponent.lowercaseString;
        for (NSString *needle in needles) {
            if ([name containsString:needle.lowercaseString]) return file.path;
        }
    }
    return nil;
}

static void VCAReloadAndApplyLiveSettings(void) {
    @autoreleasepool {
        NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:VoiceTonePreferencesDomain];
        BOOL live = [defaults boolForKey:@"liveEnabled"];
        gLiveEnabled.store(live, std::memory_order_release);
        if (!live) {
            gEngineReady.store(false, std::memory_order_release);
            gModelValid.store(false, std::memory_order_release);
            [gPipeline stop];
            gLoadedModelPath = nil;
            gLoadedF0Method = nil;
            VCASetSharedLiveState(@"Engine Not Initialized");
            return;
        }

        NSString *modelPath = [defaults stringForKey:@"rvcSelectedModelPath"];
        NSError *probeError = nil;
        VCAModelMetadata *metadata =
            [[VCAModelManager sharedManager] probeModelAtPath:modelPath error:&probeError];
        if (!metadata) {
            gModelValid.store(false, std::memory_order_release);
            gEngineReady.store(false, std::memory_order_release);
            [gPipeline stop];
            VCASetSharedLiveState(probeError ? @"Model Invalid" : @"Model Missing");
            return;
        }

        NSString *hubertPath = VCAFindDependency(modelPath,
            @[@"hubert", @"contentvec"]);
        if (!hubertPath) {
            gModelValid.store(false, std::memory_order_release);
            gEngineReady.store(false, std::memory_order_release);
            [gPipeline stop];
            VCASetSharedLiveState(@"Model Invalid");
            return;
        }
        NSString *rmvpePath = VCAFindDependency(modelPath,
            @[@"rmvpe", @"astraf0"]);

        gModelValid.store(true, std::memory_order_release);
        NSString *f0Method = [defaults stringForKey:@"rvcF0Method"];
        if (f0Method.length == 0) f0Method = @"rolling";
        float pitch = [defaults floatForKey:@"rvcPitch"];
        float indexRate = [defaults floatForKey:@"rvcIndexRate"];
        float protect = [defaults objectForKey:@"rvcProtect"]
            ? [defaults floatForKey:@"rvcProtect"] : 0.5f;

        if (gPipeline.state == VCAAudioPipelineStateReady ||
            gPipeline.state == VCAAudioPipelineStateActive) {
            if ([gLoadedModelPath isEqualToString:modelPath] &&
                [gLoadedF0Method isEqualToString:f0Method]) {
                [gPipeline setPitch:pitch error:nil];
                [gPipeline setIndexRate:indexRate protect:protect error:nil];
                gEngineReady.store(true, std::memory_order_release);
                VCASetSharedLiveState(@"Ready");
                return;
            }
        }

        NSError *startError = nil;
        BOOL started = [gPipeline startWithSynthPath:modelPath
                                           hubertPath:hubertPath
                                            rmvpePath:rmvpePath
                                            sampleRate:48000
                                                 error:&startError];
        if (!started) {
            gEngineReady.store(false, std::memory_order_release);
            VCASetSharedLiveState(@"Processing Error");
            return;
        }
        gEngineReady.store(true, std::memory_order_release);
        gLoadedModelPath = [modelPath copy];
        gLoadedF0Method = [f0Method copy];
        if (pitch != 0.f) [gPipeline setPitch:pitch error:nil];
        [gPipeline setIndexRate:indexRate protect:protect error:nil];
        VCASetSharedLiveState(@"Ready");
    }
}

static OSStatus VCAAudioUnitRenderHook(AudioUnit unit,
                                       AudioUnitRenderActionFlags *actionFlags,
                                       const AudioTimeStamp *timeStamp,
                                       UInt32 outputBus,
                                       UInt32 numberFrames,
                                       AudioBufferList *ioData) {
    if (!gOriginalAudioUnitRender) return kAudioUnitErr_Uninitialized;

    const OSStatus status = gOriginalAudioUnitRender(unit, actionFlags, timeStamp,
                                                      outputBus, numberFrames, ioData);
    if (status != noErr || outputBus != 1 || !ioData) return status;

    const UInt32 bufferCount = ioData->mNumberBuffers;
    if (bufferCount == 0) return status;

    UInt32 channels = 0;
    UInt32 totalBytes = 0;
    for (UInt32 i = 0; i < bufferCount; ++i) {
        const AudioBuffer &buffer = ioData->mBuffers[i];
        channels += buffer.mNumberChannels;
        totalBytes += buffer.mDataByteSize;
    }
    if (totalBytes == 0) return status;

    if (gLiveEnabled.load(std::memory_order_acquire) &&
        gEngineReady.load(std::memory_order_acquire) &&
        gModelValid.load(std::memory_order_acquire) &&
        gInputRing && gOutputRing) {
        alignas(16) float mono[4096];
        UInt32 useFrames = numberFrames > 4096 ? 4096 : numberFrames;
        for (UInt32 i = 0; i < useFrames; ++i) {
            float sum = 0.f;
            UInt32 channelCount = 0;
            for (UInt32 b = 0; b < bufferCount; ++b) {
                AudioBuffer &buffer = ioData->mBuffers[b];
                if (buffer.mData && buffer.mDataByteSize >= sizeof(float) * (i + 1)) {
                    float *samples = static_cast<float *>(buffer.mData);
                    for (UInt32 c = 0; c < buffer.mNumberChannels; ++c) {
                        sum += samples[i * buffer.mNumberChannels + c];
                        ++channelCount;
                    }
                }
            }
            mono[i] = channelCount > 0 ? sum / static_cast<float>(channelCount) : 0.f;
        }
        [gInputRing push:mono count:useFrames];

        alignas(16) float converted[4096];
        memset(converted, 0, sizeof(converted));
        size_t convertedCount = [gOutputRing pop:converted count:useFrames];
        if (convertedCount > 0) {
            for (UInt32 i = 0; i < convertedCount; ++i) {
                for (UInt32 b = 0; b < bufferCount; ++b) {
                    AudioBuffer &buffer = ioData->mBuffers[b];
                    if (!buffer.mData) continue;
                    float *samples = static_cast<float *>(buffer.mData);
                    for (UInt32 c = 0; c < buffer.mNumberChannels; ++c) {
                        size_t index = i * buffer.mNumberChannels + c;
                        if ((index + 1) * sizeof(float) <= buffer.mDataByteSize) {
                            samples[index] = converted[i];
                        }
                    }
                }
            }
        }
    }

    gLastFrames.store(numberFrames, std::memory_order_relaxed);
    gLastBufferCount.store(bufferCount, std::memory_order_relaxed);
    gLastChannels.store(channels, std::memory_order_relaxed);
    gLastBytes.store(totalBytes, std::memory_order_relaxed);
    gRenderCount.fetch_add(1, std::memory_order_relaxed);

    // Keep this callback real-time safe: no logging, allocation, locks, or property queries.
    return status;
}

static void VCAInstallAudioUnitRenderHook(void) {
    NSString *bundleID = NSBundle.mainBundle.bundleIdentifier;
    if (![bundleID isEqualToString:@"com.apple.VoiceMemos"]) {
        return;
    }

    gPipeline = [VCAAudioPipeline sharedPipeline];
    gInputRing = gPipeline.inputBuffer;
    gOutputRing = gPipeline.outputBuffer;
    VCAReloadAndApplyLiveSettings();

    CFNotificationCenterAddObserver(
        CFNotificationCenterGetDarwinNotifyCenter(),
        &gSettingsObserverToken,
        VCAPreferencesChanged,
        (__bridge CFStringRef)VoiceTonePreferencesChangedNotification,
        NULL,
        CFNotificationSuspensionBehaviorDeliverImmediately);

    NSNotificationCenter *notifications = NSNotificationCenter.defaultCenter;
    [notifications addObserverForName:AVAudioSessionInterruptionNotification
                               object:nil
                                queue:nil
                           usingBlock:^(NSNotification *notification) {
        NSNumber *type = notification.userInfo[AVAudioSessionInterruptionTypeKey];
        if (type.unsignedIntegerValue == AVAudioSessionInterruptionTypeEnded) {
            [gPipeline resetForRouteChange];
            VCAReloadAndApplyLiveSettings();
        } else {
            [gPipeline stop];
            gEngineReady.store(false, std::memory_order_release);
            VCASetSharedLiveState(@"Engine Not Initialized");
        }
    }];
    [notifications addObserverForName:AVAudioSessionRouteChangeNotification
                               object:nil
                                queue:nil
                           usingBlock:^(NSNotification *notification) {
        [gPipeline resetForRouteChange];
    }];

    void *symbol = dlsym(RTLD_DEFAULT, "AudioUnitRender");
    if (!symbol) {
        os_log(OS_LOG_DEFAULT, "[VoiceTone][LiveProbe] AudioUnitRender symbol unavailable in %{public}@",
               bundleID ?: @"unknown");
        return;
    }

    MSHookFunction(symbol,
                   reinterpret_cast<void *>(VCAAudioUnitRenderHook),
                   reinterpret_cast<void **>(&gOriginalAudioUnitRender));
    if (!gOriginalAudioUnitRender) {
        os_log(OS_LOG_DEFAULT, "[VoiceTone][LiveProbe] hook install failed");
        return;
    }

    os_log(OS_LOG_DEFAULT, "[VoiceTone][Live] AudioUnitRender integration installed bundle=%{public}@",
           bundleID);

    gLogTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0,
                                       dispatch_get_global_queue(QOS_CLASS_UTILITY, 0));
    if (!gLogTimer) return;

    dispatch_source_set_timer(gLogTimer, dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC),
                              2 * NSEC_PER_SEC, NSEC_PER_SEC / 4);
    dispatch_source_set_event_handler(gLogTimer, ^{
        const uint64_t count = gRenderCount.load(std::memory_order_relaxed);
        if (count == 0) return;
        if (gLiveEnabled.load(std::memory_order_acquire) &&
            gEngineReady.load(std::memory_order_acquire) &&
            gOutputRing.usableCount > 0) {
            [gPipeline markActive];
            VCASetSharedLiveState(@"Active");
        }
        os_log(OS_LOG_DEFAULT,
               "[VoiceTone][LiveProbe] input renders=%{public}llu frames=%{public}u buffers=%{public}u channels=%{public}u bytes=%{public}u",
               static_cast<unsigned long long>(count),
               gLastFrames.load(std::memory_order_relaxed),
               gLastBufferCount.load(std::memory_order_relaxed),
               gLastChannels.load(std::memory_order_relaxed),
               gLastBytes.load(std::memory_order_relaxed));
    });
    dispatch_resume(gLogTimer);
}
} // namespace

%ctor {
    @autoreleasepool {
        VCAInstallAudioUnitRenderHook();
    }
}
