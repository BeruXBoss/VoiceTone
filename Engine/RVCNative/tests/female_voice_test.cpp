// Synthetic male vowel in, measured pitch and formant out.
#include "../../../Live/VCAFemaleVoice.hpp"

#include <cstdio>
#include <memory>
#include <vector>

static const double kPi = 3.14159265358979323846;

// Glottal pulses through one resonator.
static std::vector<float> vowel(double rate, double f0, double formant, size_t count) {
    std::vector<float> out(count);
    const double r = std::exp(-kPi * 120.0 / rate);
    const double c = 2.0 * r * std::cos(2.0 * kPi * formant / rate);
    double y1 = 0, y2 = 0, phase = 0;
    for (size_t i = 0; i < count; ++i) {
        phase += f0 / rate;
        double pulse = 0;
        if (phase >= 1.0) { phase -= 1.0; pulse = 1.0; }
        const double y = pulse + c * y1 - r * r * y2;
        y2 = y1; y1 = y;
        out[i] = static_cast<float>(y * 0.08);
    }
    return out;
}

static double pitchOf(const std::vector<float> &x, size_t from, double rate) {
    int best = 0; double bestScore = 0;
    for (int lag = static_cast<int>(rate / 500); lag < static_cast<int>(rate / 60); ++lag) {
        double cross = 0, a = 0, b = 0;
        for (size_t i = from; i + lag < x.size(); ++i) {
            cross += x[i] * x[i + lag]; a += x[i] * x[i]; b += x[i + lag] * x[i + lag];
        }
        const double score = cross / std::sqrt(a * b + 1e-12);
        if (score > bestScore + 0.02) { bestScore = score; best = lag; }
    }
    return best ? rate / best : 0;
}

// Spectral centroid of 200..2500 Hz, which follows the resonator.
static double centroid(const std::vector<float> &x, size_t from, double rate) {
    double weighted = 0, total = 0;
    for (double f = 200; f <= 2500; f += 5) {
        double re = 0, im = 0;
        for (size_t i = from; i < x.size(); ++i) {
            re += x[i] * std::cos(2 * kPi * f * i / rate);
            im += x[i] * std::sin(2 * kPi * f * i / rate);
        }
        const double power = re * re + im * im;
        weighted += f * power; total += power;
    }
    return total > 0 ? weighted / total : 0;
}

int main() {
    int failures = 0;
    for (double rate : {16000.0, 24000.0, 44100.0, 48000.0}) {
        const double f0 = 120.0, semitones = 7.0, formant = 1.18;
        const size_t count = static_cast<size_t>(rate);
        const std::vector<float> dry = vowel(rate, f0, 700, count);
        std::vector<float> wet = dry;
        auto voice = std::make_unique<VCAFemaleVoice>();
        voice->prepare(rate);
        voice->set(semitones, formant);
        // Uneven block sizes, as audio units deliver them.
        const size_t blocks[] = {160, 512, 941, 1024, 64, 4096};
        for (size_t at = 0, n = 0; at < count; ++n) {
            const size_t step = std::min(blocks[n % 6], count - at);
            voice->process(wet.data() + at, step);
            at += step;
        }
        const size_t from = count / 2;
        const double pitch = pitchOf(wet, from, rate);
        const double expected = f0 * std::pow(2.0, semitones / 12.0);
        const double shift = centroid(wet, from, rate) / centroid(dry, from, rate);
        double dryPower = 0, wetPower = 0;
        for (size_t i = from; i < count; ++i) { dryPower += dry[i] * dry[i]; wetPower += wet[i] * wet[i]; }
        const double gain = std::sqrt(wetPower / dryPower);
        const bool ok = std::fabs(pitch - expected) < expected * 0.04 &&
                        shift > 1.07 && shift < 1.32 && gain > 0.4 && gain < 2.0;
        std::printf("%s rate=%.0f pitch=%.1f (want %.1f) formant x%.2f gain x%.2f latency=%.1fms\n",
                    ok ? "PASS" : "FAIL", rate, pitch, expected, shift, gain,
                    1000.0 * voice->latencySamples() / rate);
        failures += ok ? 0 : 1;
    }
    return failures ? 1 : 0;
}
