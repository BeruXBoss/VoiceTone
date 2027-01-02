# VoiceTone
Custom voice tone preferences for iOS Settings.

## Current implementation

VoiceTone keeps the existing TTS implementation independent and adds an RVC
native test harness, model scanning/probing, streaming model loading, a
preallocated lock-free audio ring, a dedicated RVC worker, and a Voice Memos
AudioUnit integration target.

Live Voice converts the microphone to a female voice with a model-free DSP
(pitch and formant shift, about 45 ms delay) inside apps that record through
AudioUnit or AudioQueue. It is not an AI voice clone. The RVC engine remains in
the tree but is not used for the microphone. Nothing has been verified on a
physical device yet; see `APP_SUPPORT.md`.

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
preserves the existing TTS voices `nv1`, `nv2`, `nv3`, and `nv4`. Physical iPhone acceptance,
microphone conversion, model inference, and Voice Memos runtime behavior are
not claimed until tested on device.

The native library is a static engine implementation; package size alone does
not prove model inference. No RVC model weights or external embedder/F0
dependencies are bundled. Users must supply and validate compatible files.
