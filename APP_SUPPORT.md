# Application support status

## Verified on a device

None yet. Host tests cover the voice DSP only.

## Integration

With Live Voice on, the tweak converts microphone audio in Voice Memos and in
installed apps that declare microphone usage, when they record through:

- RemoteIO / VoiceProcessingIO (`AudioUnitRender`, input bus 1)
- AudioQueue input

## Not covered

- Cellular phone calls and FaceTime: captured outside the app's process
- Apps where tweak injection is blocked (RootHide blacklist, anti-cheat)
- Apps that record through other capture paths

## Device checklist

| App | Tested | Other side hears converted voice |
| --- | --- | --- |
| Voice Memos | | |
| Zalo call | | |
| Messenger call | | |
| Discord voice | | |
| Each game | | |
