#import <Foundation/Foundation.h>
#import <AudioToolbox/AudioToolbox.h>
#import <AudioUnit/AudioUnit.h>
#import <os/log.h>
#import <substrate.h>
#import "Tweak/VCALiveState.h"
#include "VCAFemaleVoice.hpp"
#include "VCAPCM.hpp"
#include <atomic>
#include <ctime>

// Converts microphone audio in place, inside the app that records it. Covers
// RemoteIO / VoiceProcessingIO (AudioUnitRender, bus 1) and AudioQueue input.
// Audio captured by system daemons (cellular calls, FaceTime) never passes here.

namespace {
constexpr int kSlots = 8;
constexpr size_t kScratch = 1024;

struct Slot {
    std::atomic<void *> owner{nullptr};
    VCAPCMFormat format;
    VCAFemaleVoice voice;
    float scratch[kScratch];
};

static Slot *gSlots = nullptr;
static std::atomic<bool> gEnabled{false};
static std::atomic<float> gPitch{VoiceToneDefaultLivePitch};
static std::atomic<float> gFormant{VoiceToneDefaultLiveFormant};
static std::atomic<uint64_t> gProcessed{0};
static int gSettingsObserver;
static dispatch_source_t gStatusTimer;

static VCAPCMFormat VCAFormatFrom(const AudioStreamBasicDescription &d) {
    VCAPCMFormat format;
    if (d.mFormatID != kAudioFormatLinearPCM || (d.mFormatFlags & kAudioFormatFlagIsBigEndian)) {
        return format;
    }
    if ((d.mFormatFlags & kAudioFormatFlagIsFloat) && d.mBitsPerChannel == 32) {
        format.type = VCAPCMFormat::Float32;
    } else if (d.mBitsPerChannel == 16) {
        format.type = VCAPCMFormat::Int16;
    } else if (d.mBitsPerChannel == 32) {
        format.type = VCAPCMFormat::Fixed32;
        const int bits = (d.mFormatFlags & kLinearPCMFormatFlagsSampleFractionMask)
            >> kLinearPCMFormatFlagsSampleFractionShift;
        if (bits > 0) format.fractionBits = bits;
    }
    return format;
}

static Slot *VCAFindSlot(void *owner) {
    for (int i = 0; i < kSlots; ++i) {
        if (gSlots[i].owner.load(std::memory_order_acquire) == owner) return &gSlots[i];
    }
    return nullptr;
}

static Slot *VCAClaimSlot(void *owner, VCAPCMFormat format, double sampleRate) {
    for (int i = 0; i < kSlots; ++i) {
        void *empty = nullptr;
        if (!gSlots[i].owner.compare_exchange_strong(empty, owner)) continue;
        gSlots[i].format = format;
        gSlots[i].voice.prepare(sampleRate);
        return &gSlots[i];
    }
    return nullptr;
}

static void VCAReleaseSlot(void *owner) {
    if (Slot *slot = VCAFindSlot(owner)) slot->owner.store(nullptr, std::memory_order_release);
}

// Downmixes to mono, converts, and writes the result to every channel.
static void VCAConvert(Slot &slot, AudioBuffer *buffers, UInt32 bufferCount, size_t frames) {
    const VCAPCMFormat format = slot.format;
    if (format.type == VCAPCMFormat::Unsupported) return;
    for (UInt32 b = 0; b < bufferCount; ++b) {
        if (!buffers[b].mData || buffers[b].mNumberChannels == 0) return;
        frames = std::min<size_t>(
            frames, buffers[b].mDataByteSize / (format.bytes() * buffers[b].mNumberChannels));
    }
    slot.voice.set(gPitch.load(std::memory_order_relaxed), gFormant.load(std::memory_order_relaxed));

    for (size_t done = 0; done < frames;) {
        const size_t count = std::min(frames - done, kScratch);
        for (size_t i = 0; i < count; ++i) {
            float sum = 0.f;
            UInt32 channels = 0;
            for (UInt32 b = 0; b < bufferCount; ++b) {
                const UInt32 n = buffers[b].mNumberChannels;
                for (UInt32 c = 0; c < n; ++c, ++channels) {
                    sum += format.load(buffers[b].mData, (done + i) * n + c);
                }
            }
            slot.scratch[i] = sum / channels;
        }
        slot.voice.process(slot.scratch, count);
        for (size_t i = 0; i < count; ++i) {
            for (UInt32 b = 0; b < bufferCount; ++b) {
                const UInt32 n = buffers[b].mNumberChannels;
                for (UInt32 c = 0; c < n; ++c) {
                    format.store(buffers[b].mData, (done + i) * n + c, slot.scratch[i]);
                }
            }
        }
        done += count;
    }
    gProcessed.fetch_add(1, std::memory_order_relaxed);
}

// Runs once per audio unit, on its first input render.
static Slot *VCASlotForUnit(AudioUnit unit) {
    if (Slot *slot = VCAFindSlot(unit)) return slot;

    VCAPCMFormat format;
    AudioStreamBasicDescription stream = {};
    UInt32 size = sizeof(stream);
    AudioComponentDescription component = {};
    if (AudioComponentGetDescription(AudioComponentInstanceGetComponent(unit), &component) == noErr &&
        component.componentType == kAudioUnitType_Output &&
        (component.componentSubType == kAudioUnitSubType_RemoteIO ||
         component.componentSubType == kAudioUnitSubType_VoiceProcessingIO) &&
        AudioUnitGetProperty(unit, kAudioUnitProperty_StreamFormat, kAudioUnitScope_Output, 1,
                             &stream, &size) == noErr) {
        format = VCAFormatFrom(stream);
    }
    // Units we cannot convert keep an Unsupported slot so they are not queried again.
    return VCAClaimSlot(unit, format, stream.mSampleRate > 0 ? stream.mSampleRate : 48000);
}

static OSStatus (*origRender)(AudioUnit, AudioUnitRenderActionFlags *, const AudioTimeStamp *,
                              UInt32, UInt32, AudioBufferList *);
static OSStatus hookRender(AudioUnit unit, AudioUnitRenderActionFlags *flags,
                           const AudioTimeStamp *time, UInt32 bus, UInt32 frames,
                           AudioBufferList *data) {
    const OSStatus status = origRender(unit, flags, time, bus, frames, data);
    if (status == noErr && bus == 1 && data && data->mNumberBuffers > 0 &&
        gEnabled.load(std::memory_order_acquire)) {
        if (Slot *slot = VCASlotForUnit(unit)) {
            VCAConvert(*slot, data->mBuffers, data->mNumberBuffers, frames);
        }
    }
    return status;
}

// A restarted or destroyed unit may come back with another format.
static OSStatus (*origStart)(AudioUnit);
static OSStatus hookStart(AudioUnit unit) {
    VCAReleaseSlot(unit);
    return origStart(unit);
}

static OSStatus (*origDispose)(AudioComponentInstance);
static OSStatus hookDispose(AudioComponentInstance unit) {
    VCAReleaseSlot(unit);
    return origDispose(unit);
}

struct QueueContext {
    AudioStreamBasicDescription stream;
    AudioQueueInputCallback callback;
    void *userData;
};

static void VCAConvertQueueBuffer(const AudioStreamBasicDescription &stream,
                                  AudioQueueRef queue, AudioQueueBufferRef buffer) {
    const VCAPCMFormat format = VCAFormatFrom(stream);
    if (!gEnabled.load(std::memory_order_acquire) || !buffer || stream.mChannelsPerFrame == 0 ||
        format.type == VCAPCMFormat::Unsupported ||
        (stream.mFormatFlags & kAudioFormatFlagIsNonInterleaved)) return;
    Slot *slot = VCAFindSlot(queue);
    if (!slot) slot = VCAClaimSlot(queue, format, stream.mSampleRate);
    if (!slot) return;
    AudioBuffer audio = {stream.mChannelsPerFrame, buffer->mAudioDataByteSize, buffer->mAudioData};
    VCAConvert(*slot, &audio, 1,
               audio.mDataByteSize / (format.bytes() * stream.mChannelsPerFrame));
}

static void VCAQueueInput(void *userData, AudioQueueRef queue, AudioQueueBufferRef buffer,
                          const AudioTimeStamp *time, UInt32 packets,
                          const AudioStreamPacketDescription *descriptions) {
    QueueContext *context = static_cast<QueueContext *>(userData);
    VCAConvertQueueBuffer(context->stream, queue, buffer);
    context->callback(context->userData, queue, buffer, time, packets, descriptions);
}

static OSStatus (*origNewInput)(const AudioStreamBasicDescription *, AudioQueueInputCallback,
                                void *, CFRunLoopRef, CFStringRef, UInt32, AudioQueueRef *);
static OSStatus hookNewInput(const AudioStreamBasicDescription *format,
                             AudioQueueInputCallback callback, void *userData,
                             CFRunLoopRef runLoop, CFStringRef mode, UInt32 flags,
                             AudioQueueRef *queue) {
    if (!format || !callback) {
        return origNewInput(format, callback, userData, runLoop, mode, flags, queue);
    }
    // Deliberately not freed: a callback may still be in flight during disposal.
    QueueContext *context = new QueueContext{*format, callback, userData};
    return origNewInput(format, VCAQueueInput, context, runLoop, mode, flags, queue);
}

static OSStatus (*origNewInputDispatch)(AudioQueueRef *, const AudioStreamBasicDescription *,
                                        UInt32, dispatch_queue_t, AudioQueueInputCallbackBlock);
static OSStatus hookNewInputDispatch(AudioQueueRef *queue,
                                     const AudioStreamBasicDescription *format, UInt32 flags,
                                     dispatch_queue_t dispatchQueue,
                                     AudioQueueInputCallbackBlock block) {
    if (!format || !block) {
        return origNewInputDispatch(queue, format, flags, dispatchQueue, block);
    }
    const AudioStreamBasicDescription stream = *format;
    AudioQueueInputCallbackBlock original = [block copy];
    return origNewInputDispatch(queue, format, flags, dispatchQueue,
        ^(AudioQueueRef q, AudioQueueBufferRef buffer, const AudioTimeStamp *time,
          UInt32 packets, const AudioStreamPacketDescription *descriptions) {
            VCAConvertQueueBuffer(stream, q, buffer);
            original(q, buffer, time, packets, descriptions);
        });
}

static OSStatus (*origQueueDispose)(AudioQueueRef, Boolean);
static OSStatus hookQueueDispose(AudioQueueRef queue, Boolean immediate) {
    const OSStatus status = origQueueDispose(queue, immediate);
    if (immediate) VCAReleaseSlot(queue);
    return status;
}

#define VCA_HOOK(symbol, replacement, original) \
    MSHookFunction(reinterpret_cast<void *>(&symbol), reinterpret_cast<void *>(&replacement), \
                   reinterpret_cast<void **>(&original))

static void VCAInstallHooks(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        gSlots = new Slot[kSlots];
        VCA_HOOK(AudioUnitRender, hookRender, origRender);
        VCA_HOOK(AudioOutputUnitStart, hookStart, origStart);
        VCA_HOOK(AudioComponentInstanceDispose, hookDispose, origDispose);
        VCA_HOOK(AudioQueueNewInput, hookNewInput, origNewInput);
        VCA_HOOK(AudioQueueNewInputWithDispatchQueue, hookNewInputDispatch, origNewInputDispatch);
        VCA_HOOK(AudioQueueDispose, hookQueueDispose, origQueueDispose);

        // Lets the settings screen show that some app's microphone was really converted.
        static int token;
        static uint64_t reported;
        gStatusTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0,
                                              dispatch_get_global_queue(QOS_CLASS_UTILITY, 0));
        dispatch_source_set_timer(gStatusTimer, DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC,
                                  NSEC_PER_SEC / 2);
        dispatch_source_set_event_handler(gStatusTimer, ^{
            const uint64_t processed = gProcessed.load(std::memory_order_relaxed);
            if (processed == reported) return;
            reported = processed;
            if (VCAStateToken(VoiceToneProcessedStateName, &token)) {
                notify_set_state(token, static_cast<uint64_t>(time(nullptr)));
            }
        });
        dispatch_resume(gStatusTimer);
        os_log(OS_LOG_DEFAULT, "[VoiceTone][Live] microphone hooks installed in %{public}@",
               NSBundle.mainBundle.bundleIdentifier);
    });
}

// Hooks are installed only once Live Voice has been switched on.
static void VCAApplyLiveState(void) {
    const VCALiveState state = VCAReadLiveState();
    gPitch.store(state.pitch, std::memory_order_relaxed);
    gFormant.store(state.formant, std::memory_order_relaxed);
    if (state.enabled) VCAInstallHooks();
    gEnabled.store(state.enabled, std::memory_order_release);
}

static void VCALiveSettingsChanged(CFNotificationCenterRef, void *, CFStringRef,
                                   const void *, CFDictionaryRef) {
    VCAApplyLiveState();
}
} // namespace

%ctor {
    @autoreleasepool {
        NSBundle *bundle = NSBundle.mainBundle;
        NSString *identifier = bundle.bundleIdentifier;
        if ([identifier isEqualToString:@"com.apple.springboard"]) {
            // Restores the shared state after a reboot and keeps it alive.
            VCAPublishLiveState(VCALiveStateFromDefaults(
                [[NSUserDefaults alloc] initWithSuiteName:VoiceTonePreferencesDomain]));
            static int processedToken;
            VCAStateToken(VoiceToneProcessedStateName, &processedToken);
            return;
        }
        const BOOL installedApp =
            [bundle.bundlePath rangeOfString:@"/containers/Bundle/Application/"
                                     options:NSCaseInsensitiveSearch].location != NSNotFound;
        const BOOL usesMicrophone =
            [bundle objectForInfoDictionaryKey:@"NSMicrophoneUsageDescription"] != nil;
        if (![identifier isEqualToString:@"com.apple.VoiceMemos"] &&
            !(installedApp && usesMicrophone)) return;

        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(), &gSettingsObserver,
            VCALiveSettingsChanged, (__bridge CFStringRef)VoiceTonePreferencesChangedNotification,
            NULL, CFNotificationSuspensionBehaviorDeliverImmediately);
        VCAApplyLiveState();
    }
}
