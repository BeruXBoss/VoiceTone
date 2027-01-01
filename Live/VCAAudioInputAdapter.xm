#import <Foundation/Foundation.h>
#import <AudioToolbox/AudioToolbox.h>
#import <AudioUnit/AudioUnit.h>
#import <os/log.h>
#import <dlfcn.h>
#import <substrate.h>
#include <atomic>
#include <cstdint>

namespace {
using AudioUnitRenderFn = OSStatus (*)(AudioUnit,
                                       AudioUnitRenderActionFlags *,
                                       const AudioTimeStamp *,
                                       UInt32,
                                       UInt32,
                                       AudioBufferList *);

static AudioUnitRenderFn gOriginalAudioUnitRender = nullptr;
static dispatch_source_t gLogTimer = nil;
static std::atomic<uint64_t> gRenderCount{0};
static std::atomic<uint32_t> gLastFrames{0};
static std::atomic<uint32_t> gLastBufferCount{0};
static std::atomic<uint32_t> gLastChannels{0};
static std::atomic<uint32_t> gLastBytes{0};
static std::atomic<uint32_t> gLastSampleRate{0};
static std::atomic<int32_t> gLastStatus{noErr};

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

    gLastFrames.store(numberFrames, std::memory_order_relaxed);
    gLastBufferCount.store(bufferCount, std::memory_order_relaxed);
    gLastChannels.store(channels, std::memory_order_relaxed);
    gLastBytes.store(totalBytes, std::memory_order_relaxed);
    gLastStatus.store(status, std::memory_order_relaxed);

    // Query the stream format only occasionally; never log or allocate in this callback.
    const uint64_t count = gRenderCount.fetch_add(1, std::memory_order_relaxed) + 1;
    if ((count & 0x7F) == 1) {
        AudioStreamBasicDescription format = {};
        UInt32 size = sizeof(format);
        if (AudioUnitGetProperty(unit, kAudioUnitProperty_StreamFormat,
                                 kAudioUnitScope_Output, outputBus,
                                 &format, &size) == noErr &&
            format.mSampleRate >= 8000.0 && format.mSampleRate <= 192000.0) {
            gLastSampleRate.store(static_cast<uint32_t>(format.mSampleRate),
                                  std::memory_order_relaxed);
        }
    }
    return status;
}

static void VCAInstallAudioUnitRenderHook(void) {
    NSString *bundleID = NSBundle.mainBundle.bundleIdentifier;
    if (![bundleID isEqualToString:@"com.apple.VoiceMemos"]) {
        return;
    }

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

    os_log(OS_LOG_DEFAULT, "[VoiceTone][LiveProbe] pass-through hook installed bundle=%{public}@",
           bundleID);

    gLogTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0,
                                       dispatch_get_global_queue(QOS_CLASS_UTILITY, 0));
    if (!gLogTimer) return;

    dispatch_source_set_timer(gLogTimer, dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC),
                              2 * NSEC_PER_SEC, NSEC_PER_SEC / 4);
    dispatch_source_set_event_handler(gLogTimer, ^{
        const uint64_t count = gRenderCount.load(std::memory_order_relaxed);
        if (count == 0) return;
        os_log(OS_LOG_DEFAULT,
               "[VoiceTone][LiveProbe] input renders=%{public}llu frames=%{public}u buffers=%{public}u channels=%{public}u bytes=%{public}u sampleRate=%{public}u status=%{public}d",
               count,
               gLastFrames.load(std::memory_order_relaxed),
               gLastBufferCount.load(std::memory_order_relaxed),
               gLastChannels.load(std::memory_order_relaxed),
               gLastBytes.load(std::memory_order_relaxed),
               gLastSampleRate.load(std::memory_order_relaxed),
               gLastStatus.load(std::memory_order_relaxed));
    });
    dispatch_resume(gLogTimer);
}
} // namespace

%ctor {
    @autoreleasepool {
        VCAInstallAudioUnitRenderHook();
    }
}
