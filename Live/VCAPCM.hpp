#pragma once
// PCM <-> mono float for the layouts microphones deliver.

#include <algorithm>
#include <cstddef>
#include <cstdint>

struct VCAPCMFormat {
    enum Type { Unsupported, Float32, Int16, Fixed32 };
    Type type = Unsupported;
    int fractionBits = 31;  // Fixed32 only (24 for 8.24)

    size_t bytes() const { return type == Int16 ? 2 : 4; }
    float scale() const {
        return type == Int16 ? 32768.f
             : type == Fixed32 ? static_cast<float>(int64_t{1} << fractionBits)
             : 1.f;
    }
    float load(const void *data, size_t i) const {
        switch (type) {
            case Float32: return static_cast<const float *>(data)[i];
            case Int16: return static_cast<const int16_t *>(data)[i] / scale();
            case Fixed32: return static_cast<const int32_t *>(data)[i] / scale();
            default: return 0.f;
        }
    }
    void store(void *data, size_t i, float value) const {
        const double v = std::clamp(value, -1.f, 1.f) * static_cast<double>(scale());
        switch (type) {
            case Float32: static_cast<float *>(data)[i] = value; break;
            case Int16:
                static_cast<int16_t *>(data)[i] = static_cast<int16_t>(std::min(v, 32767.0));
                break;
            case Fixed32:
                static_cast<int32_t *>(data)[i] = static_cast<int32_t>(std::min(v, 2147483647.0));
                break;
            default: break;
        }
    }
};
