# Application support status

## Verified support

No application microphone conversion has been verified on an iPhone XS or
another physical device in this repository. Therefore there is no runtime
support claim.

## Implemented integration target

- Apple Voice Memos (`com.apple.VoiceMemos`) is the only application-specific
  AudioUnitRender integration target in the current source.

The implementation hooks only that bundle, captures float PCM from the
applicable AudioUnit buffer, submits it to a lock-free input ring, consumes
converted PCM from a lock-free output ring, and passes the original audio
unchanged when the live pipeline is not Ready or produces no output.

## Unsupported or unverified

The source does not claim support for:

- AVAudioEngine-based applications
- Audio Queue applications
- calling and voice-chat applications
- games or game voice chat
- anti-cheat protected or security-policed audio paths
- any application not listed as verified above

## CI verification status

Linux host tests, Linux DEB extraction/metadata checks, macOS package
validation, Mach-O architecture checks, and required native symbol checks are
appropriate CI evidence. They do not establish Settings.app behavior, Live
Voice conversion, or microphone output on an iPhone.

Live Voice remains disabled by project configuration and by the preferences
UI. No real-time RVC claim is valid without a compatible model and physical
device testing.
