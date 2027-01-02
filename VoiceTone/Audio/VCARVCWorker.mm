#import "VCARVCWorker.h"
#import "VCARingBuffer.h"
#import "Live/VCAVoiceProcessor.h"
#include "rvcn/rvcn.h"
#include <atomic>
#include <chrono>
#include <exception>
#include <condition_variable>
#include <mutex>
#include <thread>
#include <vector>
#include <cstring>

@interface VCARVCWorker () {
    VCAVoiceProcessor *_processor;
    VCARingBuffer *_inputBuffer;
    VCARingBuffer *_outputBuffer;
    std::thread *_thread;
    std::mutex *_mutex;
    std::condition_variable *_condition;
    std::atomic<bool> *_running;
    std::atomic<bool> *_resetRequested;
    std::atomic<uint64_t> *_chunksProcessed;
    std::atomic<int> *_state;
    std::atomic<float> *_pitch;
    std::atomic<float> *_indexRate;
    std::atomic<float> *_protect;
    std::atomic<bool> *_parametersChanged;
}
@property (nonatomic, readwrite, nullable) NSError *lastError;
@property (nonatomic, readwrite) VCARVCWorkerState state;
@end

@implementation VCARVCWorker

- (nullable instancetype)initWithProcessor:(VCAVoiceProcessor *)processor
                              inputBuffer:(VCARingBuffer *)inputBuffer
                             outputBuffer:(VCARingBuffer *)outputBuffer {
    if (!processor || !inputBuffer || !outputBuffer) return nil;
    self = [super init];
    if (!self) return nil;
    _processor = processor;
    _inputBuffer = inputBuffer;
    _outputBuffer = outputBuffer;
    _mutex = new std::mutex();
    _condition = new std::condition_variable();
    _running = new std::atomic<bool>(false);
    _resetRequested = new std::atomic<bool>(false);
    _chunksProcessed = new std::atomic<uint64_t>(0);
    _state = new std::atomic<int>(VCARVCWorkerStateIdle);
    _pitch = new std::atomic<float>(0.f);
    _indexRate = new std::atomic<float>(0.f);
    _protect = new std::atomic<float>(0.5f);
    _parametersChanged = new std::atomic<bool>(false);
    return self;
}

- (void)dealloc {
    [self stop];
    delete _thread;
    delete _mutex;
    delete _condition;
    delete _running;
    delete _resetRequested;
    delete _chunksProcessed;
    delete _state;
    delete _pitch;
    delete _indexRate;
    delete _protect;
    delete _parametersChanged;
}

- (VCARVCWorkerState)state {
    return static_cast<VCARVCWorkerState>(_state->load(std::memory_order_acquire));
}

- (void)setState:(VCARVCWorkerState)state {
    _state->store(static_cast<int>(state), std::memory_order_release);
}

- (uint64_t)chunksProcessed {
    return _chunksProcessed ? _chunksProcessed->load(std::memory_order_relaxed) : 0;
}

- (BOOL)start {
    if (_running->load(std::memory_order_acquire)) {
        return self.state == VCARVCWorkerStateReady ||
               self.state == VCARVCWorkerStateProcessing;
    }
    self.lastError = nil;
    _running->store(true, std::memory_order_release);
    self.state = VCARVCWorkerStateLoading;

    rvcn_stream_info info;
    memset(&info, 0, sizeof info);
    NSError *infoError = nil;
    if (![_processor getStreamInfo:&info error:&infoError]) {
        self.lastError = infoError;
        self.state = VCARVCWorkerStateError;
        _running->store(false, std::memory_order_release);
        return NO;
    }
    int32_t chunkInput = info.chunk_in_samples > 0 ? info.chunk_in_samples : 3840;
    int32_t chunkOutput = info.chunk_out_samples > 0 ? info.chunk_out_samples : 3840;

    VCARVCWorker * __unsafe_unretained worker = self;
    VCAVoiceProcessor * __unsafe_unretained processor = _processor;
    _thread = new std::thread([worker, processor, chunkInput, chunkOutput]() {
        @autoreleasepool {
          try {
            std::vector<float> input(static_cast<size_t>(chunkInput), 0.f);
            std::vector<float> output(static_cast<size_t>(chunkOutput + 4096), 0.f);
            worker.state = VCARVCWorkerStateReady;
            worker->_condition->notify_all();
            while (worker->_running->load(std::memory_order_acquire)) {
                if (worker->_resetRequested->exchange(false, std::memory_order_acq_rel)) {
                    NSError *resetError = nil;
                    if (![processor resetStreamError:&resetError]) {
                        worker.lastError = resetError;
                        worker.state = VCARVCWorkerStateError;
                        worker->_condition->notify_all();
                        break;
                    }
                }

                size_t available = [worker->_inputBuffer usableCount];
                if (available < static_cast<size_t>(chunkInput)) {
                    std::unique_lock<std::mutex> lock(*worker->_mutex);
                    worker->_condition->wait_for(lock, std::chrono::milliseconds(5));
                    continue;
                }

                size_t popped = [worker->_inputBuffer pop:input.data() count:static_cast<size_t>(chunkInput)];
                if (popped != static_cast<size_t>(chunkInput)) continue;

                if (worker->_parametersChanged->exchange(false, std::memory_order_acq_rel)) {
                    NSError *parameterError = nil;
                    if (![processor setPitchShiftSemitones:worker->_pitch->load(std::memory_order_relaxed)
                                                     error:&parameterError] ||
                        ![processor setIndexRatio:worker->_indexRate->load(std::memory_order_relaxed)
                                         protect:worker->_protect->load(std::memory_order_relaxed)
                                            error:&parameterError]) {
                        worker.lastError = parameterError;
                        worker.state = VCARVCWorkerStateError;
                        worker->_condition->notify_all();
                        break;
                    }
                }

                int32_t written = 0;
                NSError *processError = nil;
                worker.state = VCARVCWorkerStateProcessing;
                BOOL ok = [processor processMonoFloatInput:input.data()
                                             sampleCount:chunkInput
                                                  output:output.data()
                                          outputCapacity:static_cast<int32_t>(output.size())
                                          samplesWritten:&written
                                                    error:&processError];
                if (!ok) {
                    worker.lastError = processError;
                    worker.state = VCARVCWorkerStateError;
                    worker->_condition->notify_all();
                    break;
                }
                if (written > 0) [worker->_outputBuffer push:output.data() count:static_cast<size_t>(written)];
                worker->_chunksProcessed->fetch_add(1, std::memory_order_relaxed);
                worker.state = VCARVCWorkerStateReady;
            }
          } catch (const std::exception &exception) {
            NSString *message = [NSString stringWithUTF8String:exception.what()];
            worker.lastError = [NSError errorWithDomain:@"com.beruxboss.voicetone.audio"
                                                    code:-6
                                                userInfo:@{NSLocalizedDescriptionKey:
                                                               message ?: @"RVC worker allocation failed."}];
            worker.state = VCARVCWorkerStateError;
            worker->_condition->notify_all();
          } catch (...) {
            worker.lastError = [NSError errorWithDomain:@"com.beruxboss.voicetone.audio"
                                                    code:-7
                                                userInfo:@{NSLocalizedDescriptionKey:
                                                               @"RVC worker failed with an unknown exception."}];
            worker.state = VCARVCWorkerStateError;
            worker->_condition->notify_all();
          }
        }
    });

    {
        std::unique_lock<std::mutex> lock(*_mutex);
        const bool signaled = _condition->wait_for(
            lock, std::chrono::seconds(5), [self]() {
                const VCARVCWorkerState current = self.state;
                return current == VCARVCWorkerStateReady ||
                       current == VCARVCWorkerStateProcessing ||
                       current == VCARVCWorkerStateError;
            });
        if (!signaled || self.state == VCARVCWorkerStateError) {
            NSError *startupError = self.lastError;
            if (!signaled) {
                startupError = [NSError errorWithDomain:@"com.beruxboss.voicetone.audio"
                                                    code:-8
                                                userInfo:@{NSLocalizedDescriptionKey:
                                                               @"Timed out waiting for the RVC worker thread to become ready."}];
                self.lastError = startupError;
                self.state = VCARVCWorkerStateError;
            }
            _running->store(false, std::memory_order_release);
            _condition->notify_all();
            if (_thread && _thread->joinable()) _thread->join();
            delete _thread;
            _thread = nullptr;
            if (!startupError) {
                startupError = [NSError errorWithDomain:@"com.beruxboss.voicetone.audio"
                                                    code:-9
                                                userInfo:@{NSLocalizedDescriptionKey:
                                                               @"RVC worker failed during startup."}];
                self.lastError = startupError;
            }
            return NO;
        }
    }
    return YES;
}

- (void)stop {
    if (!_running) return;
    _running->store(false, std::memory_order_release);
    if (_condition) _condition->notify_all();
    if (_thread) {
        if (_thread->joinable()) _thread->join();
        delete _thread;
        _thread = nullptr;
    }
    self.state = VCARVCWorkerStateStopped;
}

- (void)resetStream {
    _resetRequested->store(true, std::memory_order_release);
    if (_condition) _condition->notify_one();
}

- (void)setPitch:(float)pitch indexRate:(float)indexRate protect:(float)protect {
    _pitch->store(pitch, std::memory_order_relaxed);
    _indexRate->store(indexRate, std::memory_order_relaxed);
    _protect->store(protect, std::memory_order_relaxed);
    _parametersChanged->store(true, std::memory_order_release);
    if (_condition) _condition->notify_one();
}

@end
