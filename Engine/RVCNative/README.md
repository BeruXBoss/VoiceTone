# RVC Native Engine for VoiceTone

This directory contains a CPU-only static iOS build of `w-okada/voice-changer`, branch `v.3`, resolved to upstream commit `0907c0c8089aa62c79e95a885483b9190167843e` for this integration. The source is under MIT; the complete notice is in [`LICENSE`](LICENSE).

## Contents and build changes

- `include/rvcn/`: the upstream C API and its CPU headers.
- `src/`: `rvcn_c.cpp`, `rvcn_stream.cpp`, and `rvcn_internal.hpp`.
- `lib/librvcn.a`: arm64 base archive. The VoiceTone build workflow compiles the arm64e slice, combines both slices, and verifies the required stream symbols before packaging and uploading the universal archive.
- Both slices use C++20, `-O3 -DNDEBUG`, `-march=armv8-a`, `-ffp-contract=off`, and libc++.
- GPU/plugin backends and third-party GPU SDKs are excluded. The build verifies the required `rvcn_stream_*` symbols before publishing the artifact.
- `Live/VCARVCAdapter.mm` wraps stream creation, processing, reset, pitch changes, and destruction. It is not connected to the audio callback; the Live Voice UI and existing controllers remain unchanged.

To reproduce the library, use the `Build RVC Native iOS` workflow in [`BeruXBoss/RVCNative-iOS-Test`](https://github.com/BeruXBoss/RVCNative-iOS-Test). Its artifacts include the library and the source snapshot. No model files are included.
