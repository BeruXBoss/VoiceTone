#import "VCARingBuffer.h"
#include "VCASPSCRingBuffer.hpp"
#include <memory>
#include <cstdlib>

@interface VCARingBuffer () {
    float *_buffer;
    size_t _capacity;
    VCASPSCRingBuffer *_ring;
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
    if (_buffer) _ring = new (std::nothrow) VCASPSCRingBuffer(_buffer, capacity);
    if (!_buffer || !_ring) {
        free(_buffer);
        delete _ring;
        _buffer = nullptr;
        _ring = nullptr;
        return nil;
    }
    return self;
}

- (void)dealloc {
    free(_buffer);
    delete _ring;
}

- (size_t)usableCount {
    return _ring ? _ring->usableCount() : 0;
}

- (uint64_t)underrunCount {
    return _ring ? _ring->underrunCount() : 0;
}

- (uint64_t)overrunCount {
    return _ring ? _ring->overrunCount() : 0;
}

- (size_t)push:(const float *)samples count:(size_t)count {
    return _ring ? _ring->push(samples, count) : 0;
}

- (size_t)pop:(float *)samples count:(size_t)count {
    return _ring ? _ring->pop(samples, count) : 0;
}

- (size_t)copy:(float *)samples count:(size_t)count {
    return _ring ? _ring->copy(samples, count) : 0;
}

- (void)resetCounters {
    if (_ring) _ring->resetCounters();
}

- (void)reset {
    if (_ring) _ring->reset();
}

@end
