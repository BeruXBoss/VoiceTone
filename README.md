# VoiceTone
Custom voice tone preferences for iOS Settings.

## Current implementation

VoiceTone keeps the existing TTS implementation independent and adds an RVC
native test harness, model scanning/probing, streaming model loading, a
preallocated lock-free audio ring, a dedicated RVC worker, and a Voice Memos
AudioUnit integration target.

The Live Voice implementation is not runtime-ready until a compatible RVC
model, HuBERT dependency, and where required an RMVPE/AstraF0 dependency are
provided on-device. No model is bundled. Physical iPhone XS measurement and
conversion verification are still required.

Source licensing and application support boundaries are documented in:

- `THIRD_PARTY_LICENSES.md`
- `APP_SUPPORT.md`

## Build and package verification

The repository workflow builds the native engine and VoiceTone package from
the current source, validates the package on Linux and macOS, and publishes
the same raw DEB only after both validations and their SHA256 checks agree.

The final package is:

- Package: `com.beruxboss.voicetone`
- Version: `1.0.0`
- Architecture: `iphoneos-arm64e`
- Release:
  https://github.com/BeruXBoss/VoiceTone/releases/tag/v1.0.0

The workflow reports native symbols in both arm64 and arm64e slices and
preserves the existing TTS voices `nv1`, `nv2`, `nv3`, and `nv4`. Live Voice
remains disabled in the preferences UI. Physical iPhone acceptance,
microphone conversion, model inference, and Voice Memos runtime behavior are
not claimed until tested on device.

The native library is a static engine implementation; package size alone does
not prove model inference. No RVC model weights or external embedder/F0
dependencies are bundled. Users must supply and validate compatible files.
