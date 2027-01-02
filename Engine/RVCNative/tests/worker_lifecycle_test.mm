#import <Foundation/Foundation.h>
#import "VoiceTone/Audio/VCARingBuffer.h"
#import "VoiceTone/Audio/VCARVCWorker.h"
#import "Live/VCAVoiceProcessor.h"
#include "rvcn/rvcn.h"

#include <atomic>
#include <chrono>
#include <cstdio>
#include <functional>
#include <thread>
#include <cstring>

@interface FakeVoiceProcessor : NSObject {
@public
    std::atomic<uint32_t> resetCount;
    std::atomic<uint32_t> processedCount;
    std::atomic<uint32_t> parameterCount;
}
- (BOOL)getStreamInfo:(void *)info error:(NSError **)error;
- (BOOL)resetStreamError:(NSError **)error;
- (BOOL)setPitchShiftSemitones:(float)pitch error:(NSError **)error;
- (BOOL)setIndexRatio:(float)ratio protect:(float)protect error:(NSError **)error;
- (BOOL)processMonoFloatInput:(const float *)input
                  sampleCount:(int32_t)count
                       output:(float *)output
               outputCapacity:(int32_t)capacity
               samplesWritten:(int32_t *)written
                        error:(NSError **)error;
@end

@implementation FakeVoiceProcessor
- (BOOL)getStreamInfo:(void *)info error:(NSError **)error {
    rvcn_stream_info value{};
    value.chunk_in_samples = 32;
    value.chunk_out_samples = 32;
    memcpy(info, &value, sizeof(value));
    if (error) *error = nil;
    return YES;
}
- (BOOL)resetStreamError:(NSError **)error {
    resetCount.fetch_add(1, std::memory_order_relaxed);
    if (error) *error = nil;
    return YES;
}
- (BOOL)setPitchShiftSemitones:(float)pitch error:(NSError **)error {
    parameterCount.fetch_add(1, std::memory_order_relaxed);
    if (error) *error = nil;
    return YES;
}
- (BOOL)setIndexRatio:(float)ratio protect:(float)protect error:(NSError **)error {
    parameterCount.fetch_add(1, std::memory_order_relaxed);
    if (error) *error = nil;
    return YES;
}
- (BOOL)processMonoFloatInput:(const float *)input
                  sampleCount:(int32_t)count
                       output:(float *)output
               outputCapacity:(int32_t)capacity
               samplesWritten:(int32_t *)written
                        error:(NSError **)error {
    if (count > capacity) return NO;
    memcpy(output, input, sizeof(float) * static_cast<size_t>(count));
    *written = count;
    processedCount.fetch_add(1, std::memory_order_relaxed);
    if (error) *error = nil;
    return YES;
}
@end

static bool expect(bool condition, const char *name) {
    std::fprintf(stderr, "%s: %s\n", condition ? "PASS" : "FAIL", name);
    return condition;
}

static bool waitFor(const std::function<bool()> &predicate) {
    const auto deadline = std::chrono::steady_clock::now() + std::chrono::seconds(2);
    while (std::chrono::steady_clock::now() < deadline) {
        if (predicate()) return true;
        std::this_thread::sleep_for(std::chrono::milliseconds(1));
    }
    return predicate();
}

int main() {
    @autoreleasepool {
        bool passed = true;
        FakeVoiceProcessor *processor = [FakeVoiceProcessor new];
        VCARingBuffer *input = [[VCARingBuffer alloc] initWithCapacity:256];
        VCARingBuffer *output = [[VCARingBuffer alloc] initWithCapacity:256];
        VCARVCWorker *worker = [[VCARVCWorker alloc]
            initWithProcessor:(VCAVoiceProcessor *)processor
                 inputBuffer:input outputBuffer:output];
        const BOOL firstStart = [worker start];
        const VCARVCWorkerState stateAfterStart = worker.state;
        const BOOL secondStart = [worker start];
        passed &= expect(firstStart && secondStart, "worker starts idempotently");
        passed &= expect(stateAfterStart == VCARVCWorkerStateReady &&
                         worker.state == VCARVCWorkerStateReady,
                         "start returns only after worker reaches Ready");

        [worker setPitch:1.f indexRate:0.25f protect:0.1f];
        float inputSamples[32], outputSamples[32]{};
        for (int i = 0; i < 32; ++i) inputSamples[i] = static_cast<float>(i + 1);
        passed &= expect([input push:inputSamples count:32] == 32, "feed worker input chunk");
        passed &= expect(waitFor([&] { return worker.chunksProcessed == 1; }),
                         "worker processes a chunk");
        passed &= expect([output pop:outputSamples count:32] == 32 &&
                         outputSamples[0] == 1.f && outputSamples[31] == 32.f,
                         "worker forwards processor output");
        passed &= expect(processor->parameterCount.load() == 2,
                         "worker applies queued parameters on processing thread");

        [worker resetStream];
        passed &= expect(waitFor([&] { return processor->resetCount.load() == 1; }),
                         "worker resets stream on its processing thread");
        [worker stop];
        passed &= expect(worker.state == VCARVCWorkerStateStopped,
                         "stop joins worker and enters Stopped");
        passed &= expect([worker start] &&
                         waitFor([&] { return worker.state == VCARVCWorkerStateReady; }),
                         "worker can restart after stop");
        [worker stop];
        worker = nil;

        __weak VCARVCWorker *weakWorker = nil;
        @autoreleasepool {
            VCARVCWorker *temporary = [[VCARVCWorker alloc]
                initWithProcessor:(VCAVoiceProcessor *)processor
                     inputBuffer:input outputBuffer:output];
            weakWorker = temporary;
            passed &= expect([temporary start], "shutdown fixture starts");
            temporary = nil;
        }
        passed &= expect(weakWorker == nil, "worker deallocation shuts down its thread");
        return passed ? 0 : 1;
    }
}
