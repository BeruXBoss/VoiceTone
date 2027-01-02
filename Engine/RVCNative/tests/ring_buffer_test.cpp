#include "VoiceTone/Audio/VCASPSCRingBuffer.hpp"

#include <array>
#include <atomic>
#include <cstdio>
#include <thread>
#include <vector>

static bool expect(bool condition, const char *name) {
    std::fprintf(stderr, "%s: %s\n", condition ? "PASS" : "FAIL", name);
    return condition;
}

int main() {
    bool passed = true;
    std::array<float, 4> storage{};
    VCASPSCRingBuffer ring(storage.data(), storage.size());
    const float initial[] = {1, 2, 3};
    float output[8]{};

    passed &= expect(ring.push(initial, 3) == 3, "push initial sequence");
    passed &= expect(ring.pop(output, 2) == 2 && output[0] == 1 && output[1] == 2,
                     "pop before wraparound");
    const float wrapped[] = {4, 5, 6};
    passed &= expect(ring.push(wrapped, 3) == 3, "push across wraparound");
    passed &= expect(ring.pop(output, 4) == 4 &&
                     output[0] == 3 && output[1] == 4 && output[2] == 5 && output[3] == 6,
                     "preserve order across wraparound");

    const float overflow[] = {7, 8, 9, 10, 11};
    passed &= expect(ring.push(overflow, 5) == 4 && ring.overrunCount() == 1,
                     "count dropped overrun samples");
    passed &= expect(ring.pop(output, 6) == 4 && ring.underrunCount() == 2,
                     "count missing underrun samples");
    ring.reset();
    passed &= expect(ring.usableCount() == 0 && ring.overrunCount() == 0 &&
                     ring.underrunCount() == 0, "reset indices and counters");

    constexpr size_t total = 500000;
    std::array<float, 64> concurrentStorage{};
    VCASPSCRingBuffer concurrent(concurrentStorage.data(), concurrentStorage.size());
    std::atomic<bool> producerDone{false};
    std::atomic<bool> sequenceValid{true};
    std::thread producer([&] {
        for (size_t i = 0; i < total; ++i) {
            const float value = static_cast<float>(i);
            while (concurrent.push(&value, 1) == 0) std::this_thread::yield();
        }
        producerDone.store(true, std::memory_order_release);
    });
    std::thread consumer([&] {
        size_t expected = 0;
        while (expected < total) {
            float value = -1;
            if (concurrent.pop(&value, 1) == 0) {
                if (producerDone.load(std::memory_order_acquire)) {
                    sequenceValid.store(false, std::memory_order_relaxed);
                    return;
                }
                std::this_thread::yield();
                continue;
            }
            if (value != static_cast<float>(expected++)) {
                sequenceValid.store(false, std::memory_order_relaxed);
                return;
            }
        }
    });
    producer.join();
    consumer.join();
    passed &= expect(sequenceValid.load(), "concurrent SPSC preserves every sample in order");
    return passed ? 0 : 1;
}
