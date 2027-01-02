#pragma once
// Model-free real-time female voice changer (TD-PSOLA): pitch and formants are
// shifted independently. Mono, in place, no allocation or locks in process().

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstring>

class VCAFemaleVoice {
public:
    void prepare(double sampleRate) {
        rate_ = std::clamp(sampleRate, 8000.0, 48000.0);
        maxPeriod_ = static_cast<int>(rate_ / kMinF0);
        delay_ = 3 * maxPeriod_ + 32;
        decimation_ = std::max(1, static_cast<int>(rate_ / 8000.0));
        reset();
    }

    void reset() {
        std::memset(input_, 0, sizeof(input_));
        std::memset(output_, 0, sizeof(output_));
        std::memset(weight_, 0, sizeof(weight_));
        written_ = 0;
        synthesis_ = 0;
        previousMark_ = mark_ = 0;
        period_ = static_cast<int>(rate_ * 0.005);
        voiced_ = false;
        nextAnalysis_ = 0;
    }

    void set(float semitones, float formantRatio) {
        pitch_ = std::pow(2.f, std::clamp(semitones, -12.f, 12.f) / 12.f);
        formant_ = std::clamp(formantRatio, 0.8f, 1.4f);
    }

    int latencySamples() const { return delay_; }

    void process(float *samples, size_t count) {
        while (count > 0) {
            const size_t step = std::min<size_t>(count, 256);
            processBlock(samples, step);
            samples += step;
            count -= step;
        }
    }

private:
    static constexpr int kSize = 16384;  // power of two
    static constexpr int kMask = kSize - 1;
    static constexpr double kMinF0 = 70.0;
    static constexpr double kMaxF0 = 400.0;

    float at(int64_t i) const { return i < 0 ? 0.f : input_[i & kMask]; }

    void processBlock(float *samples, size_t count) {
        const int64_t start = written_;
        for (size_t i = 0; i < count; ++i) input_[(start + i) & kMask] = samples[i];
        written_ += count;

        if (written_ >= nextAnalysis_) {
            detectPitch();
            nextAnalysis_ = written_ + static_cast<int64_t>(rate_ * 0.01);
        }
        while (synthesis_ <= written_ - 2 * maxPeriod_) addGrain();

        for (size_t i = 0; i < count; ++i) {
            const int64_t position = start + static_cast<int64_t>(i) - delay_;
            float value = 0.f;
            if (position >= 0) {
                const int64_t k = position & kMask;
                value = output_[k] / std::max(weight_[k], 0.5f);
                output_[k] = 0.f;
                weight_[k] = 0.f;
            }
            samples[i] = std::clamp(value, -1.f, 1.f);
        }
    }

    // Normalised autocorrelation on a decimated copy of the latest 45 ms.
    void detectPitch() {
        const int d = decimation_;
        const double low = rate_ / d;
        const int length = std::min(static_cast<int>(low * 0.045), kWindow);
        const int64_t begin = written_ - static_cast<int64_t>(length) * d;
        float energy = 0.f;
        for (int i = 0; i < length; ++i) {
            float sum = 0.f;
            for (int j = 0; j < d; ++j) sum += at(begin + static_cast<int64_t>(i) * d + j);
            window_[i] = sum / d;
            energy += window_[i] * window_[i];
        }
        const int minLag = std::max(2, static_cast<int>(low / kMaxF0));
        const int maxLag = std::min(static_cast<int>(low / kMinF0), length / 2);
        voiced_ = false;
        if (energy / length > 1e-6f && maxLag > minLag) {
            float best = 0.f;
            for (int lag = minLag; lag <= maxLag; ++lag) {
                float cross = 0.f, a = 0.f, b = 0.f;
                for (int i = 0; i + lag < length; ++i) {
                    cross += window_[i] * window_[i + lag];
                    a += window_[i] * window_[i];
                    b += window_[i + lag] * window_[i + lag];
                }
                score_[lag] = cross / std::sqrt(a * b + 1e-12f);
                best = std::max(best, score_[lag]);
            }
            // First peak close to the best one avoids octave-down errors.
            for (int lag = minLag + 1; best > 0.45f && lag < maxLag; ++lag) {
                if (score_[lag] >= 0.85f * best && score_[lag] >= score_[lag - 1] &&
                    score_[lag] >= score_[lag + 1]) {
                    period_ = std::min(lag * d, maxPeriod_);
                    voiced_ = true;
                    break;
                }
            }
        }
        if (!voiced_) period_ = static_cast<int>(rate_ * 0.005);
    }

    // Keeps analysis marks one period apart, snapped to the local waveform peak.
    void advanceMarks(int64_t target) {
        while (mark_ + period_ / 2 < target) {
            int64_t next = mark_ + period_;
            if (voiced_) {
                const int radius = period_ / 8;
                int64_t best = next;
                for (int64_t i = next - radius; i <= next + radius; ++i) {
                    if (at(i) > at(best)) best = i;
                }
                next = best;
            }
            previousMark_ = mark_;
            mark_ = next;
        }
    }

    void addGrain() {
        advanceMarks(synthesis_);
        const int64_t source =
            std::llabs(previousMark_ - synthesis_) < std::llabs(mark_ - synthesis_)
                ? previousMark_ : mark_;
        const int period = period_;
        const float formant = formant_;
        const int half = std::max(2, static_cast<int>(period / formant));
        for (int i = -half; i <= half; ++i) {
            const int64_t position = synthesis_ + i;
            if (position < 0) continue;
            const float offset = i * formant;
            const float base = std::floor(offset);
            const float fraction = offset - base;
            const int64_t from = source + static_cast<int64_t>(base);
            const float value = at(from) + fraction * (at(from + 1) - at(from));
            const float window = 0.5f + 0.5f * std::cos(3.14159265f * i / half);
            output_[position & kMask] += value * window;
            weight_[position & kMask] += window;
        }
        const float ratio = voiced_ ? pitch_ : 1.f;
        synthesis_ += std::max(1, static_cast<int>(period / ratio));
    }

    static constexpr int kWindow = 600;

    float input_[kSize] = {};
    float output_[kSize] = {};
    float weight_[kSize] = {};
    float window_[kWindow] = {};
    float score_[kWindow / 2 + 1] = {};
    double rate_ = 48000.0;
    int64_t written_ = 0;
    int64_t synthesis_ = 0;
    int64_t previousMark_ = 0;
    int64_t mark_ = 0;
    int64_t nextAnalysis_ = 0;
    int maxPeriod_ = 685;
    int delay_ = 2087;
    int decimation_ = 6;
    int period_ = 240;
    bool voiced_ = false;
    float pitch_ = 1.5f;
    float formant_ = 1.16f;
};
