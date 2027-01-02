#pragma once

#include <algorithm>
#include <atomic>
#include <cstddef>
#include <cstdint>

class VCASPSCRingBuffer {
public:
    VCASPSCRingBuffer(float *buffer, size_t capacity) : buffer_(buffer), capacity_(capacity) {}

    size_t usableCount() const {
        const size_t head = head_.load(std::memory_order_acquire);
        const size_t tail = tail_.load(std::memory_order_acquire);
        return tail - head;
    }

    uint64_t underrunCount() const { return underrun_.load(std::memory_order_relaxed); }
    uint64_t overrunCount() const { return overrun_.load(std::memory_order_relaxed); }

    size_t push(const float *samples, size_t count) {
        if (!samples || count == 0) return 0;
        const size_t head = head_.load(std::memory_order_acquire);
        const size_t tail = tail_.load(std::memory_order_relaxed);
        const size_t accepted = std::min(count, capacity_ - (tail - head));
        if (accepted < count) overrun_.fetch_add(count - accepted, std::memory_order_relaxed);
        for (size_t i = 0; i < accepted; ++i) buffer_[(tail + i) % capacity_] = samples[i];
        tail_.store(tail + accepted, std::memory_order_release);
        return accepted;
    }

    size_t pop(float *samples, size_t count) {
        if (!samples || count == 0) return 0;
        const size_t head = head_.load(std::memory_order_relaxed);
        const size_t tail = tail_.load(std::memory_order_acquire);
        const size_t available = std::min(count, tail - head);
        if (available < count) underrun_.fetch_add(count - available, std::memory_order_relaxed);
        for (size_t i = 0; i < available; ++i) samples[i] = buffer_[(head + i) % capacity_];
        head_.store(head + available, std::memory_order_release);
        return available;
    }

    size_t copy(float *samples, size_t count) const {
        if (!samples || count == 0) return 0;
        const size_t head = head_.load(std::memory_order_acquire);
        const size_t tail = tail_.load(std::memory_order_acquire);
        const size_t available = std::min(count, tail - head);
        for (size_t i = 0; i < available; ++i) samples[i] = buffer_[(head + i) % capacity_];
        return available;
    }

    void resetCounters() {
        underrun_.store(0, std::memory_order_relaxed);
        overrun_.store(0, std::memory_order_relaxed);
    }

    // Reset only when producer and consumer are quiescent.
    void reset() {
        head_.store(0, std::memory_order_release);
        tail_.store(0, std::memory_order_release);
        resetCounters();
    }

private:
    float *buffer_;
    size_t capacity_;
    std::atomic<size_t> head_{0};
    std::atomic<size_t> tail_{0};
    std::atomic<uint64_t> underrun_{0};
    std::atomic<uint64_t> overrun_{0};
};
