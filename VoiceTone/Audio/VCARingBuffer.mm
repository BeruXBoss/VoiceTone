#import "VCARingBuffer.h"
#include <atomic>
#include <memory>
#include <cstring>
#include <algorithm>
#include <cstdlib>

@interface VCARingBuffer () {
    float *_buffer;
    size_t _capacity;
    std::atomic<size_t> *_head;
    std::atomic<size_t> *_tail;
    std::atomic<uint64_t> *_underrun;
    std::atomic<uint64_t> *_overrun;
}
@end

@implementation VCARingBuffer

@synthesize capacity = _capacity;

- (nullable instancetype)initWithCapacity:(size_t)capacity {
    if (capacity == 0) return nil;
    self = [super init];
    if (!self) return nil;
    _capacity = capacity;
    _buffer = static_cast<float *>(calloc(capacity, sizeof(float)));
    _head = new (std::nothrow) std::atomic<size_t>(0);
    _tail = new (std::nothrow) std::atomic<size_t>(0);
    _underrun = new (std::nothrow) std::atomic<uint64_t>(0);
    _overrun = new (std::nothrow) std::atomic<uint64_t>(0);
    if (!_buffer || !_head || !_tail || !_underrun || !_overrun) {
        free(_buffer);
        delete _head;
        delete _tail;
        delete _underrun;
        delete _overrun;
        _buffer = nullptr;
        _head = _tail = nullptr;
        _underrun = _overrun = nullptr;
        return nil;
    }
    return self;
}

- (void)dealloc {
    free(_buffer);
    delete _head;
    delete _tail;
    delete _underrun;
    delete _overrun;
}

- (size_t)usableCount {
    if (!_head || !_tail) return 0;
    size_t tail = _tail->load(std::memory_order_acquire);
    size_t head = _head->load(std::memory_order_acquire);
    return tail - head;
}

- (uint64_t)underrunCount {
    return _underrun ? _underrun->load(std::memory_order_relaxed) : 0;
}

- (uint64_t)overrunCount {
    return _overrun ? _overrun->load(std::memory_order_relaxed) : 0;
}

- (size_t)push:(const float *)samples count:(size_t)count {
    if (!samples || count == 0) return 0;
    size_t head = _head->load(std::memory_order_acquire);
    size_t tail = _tail->load(std::memory_order_relaxed);
    size_t used = tail - head;
    size_t free = _capacity - used;
    size_t accepted = std::min(count, free);
    if (accepted < count) _overrun->fetch_add(count - accepted, std::memory_order_relaxed);
    for (size_t i = 0; i < accepted; ++i) {
        _buffer[(tail + i) % _capacity] = samples[i];
    }
    tail += accepted;
    _tail->store(tail, std::memory_order_release);
    return accepted;
}

- (size_t)pop:(float *)samples count:(size_t)count {
    if (!samples || count == 0) return 0;
    size_t head = _head->load(std::memory_order_relaxed);
    size_t tail = _tail->load(std::memory_order_acquire);
    size_t used = tail - head;
    size_t available = std::min(count, used);
    if (available < count) _underrun->fetch_add(count - available, std::memory_order_relaxed);
    for (size_t i = 0; i < available; ++i) {
        samples[i] = _buffer[(head + i) % _capacity];
    }
    head += available;
    _head->store(head, std::memory_order_release);
    return available;
}

- (size_t)copy:(float *)samples count:(size_t)count {
    if (!samples || count == 0) return 0;
    size_t head = _head->load(std::memory_order_acquire);
    size_t tail = _tail->load(std::memory_order_acquire);
    size_t used = tail - head;
    size_t available = std::min(count, used);
    for (size_t i = 0; i < available; ++i) {
        samples[i] = _buffer[(head + i) % _capacity];
    }
    return available;
}

- (void)resetCounters {
    _underrun->store(0, std::memory_order_relaxed);
    _overrun->store(0, std::memory_order_relaxed);
}

- (void)reset {
    if (!_head || !_tail) return;
    _head->store(0, std::memory_order_release);
    _tail->store(0, std::memory_order_release);
    [self resetCounters];
}

@end
