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

This README update verifies the documentation contribution workflow.
