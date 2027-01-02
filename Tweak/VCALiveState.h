#import <Foundation/Foundation.h>
#include <notify.h>
#include <stdint.h>
#import "VoiceSettings.h"

// Sandboxed apps cannot read our preferences file, so the live settings are
// mirrored into a Darwin notify state, which every process can read.
#define VoiceToneLiveStateName "com.beruxboss.voicetone.live"
#define VoiceToneProcessedStateName "com.beruxboss.voicetone.processed"
#define VoiceToneDefaultLivePitch 7.0f
#define VoiceToneDefaultLiveFormant 1.16f

typedef struct {
    BOOL enabled;
    float pitch;    // semitones
    float formant;  // ratio
} VCALiveState;

// Registrations are kept for the life of the process: state is discarded once
// nobody holds the name.
static inline int VCAStateToken(const char *name, int *token) {
    if (*token == 0 && notify_register_check(name, token) != NOTIFY_STATUS_OK) *token = 0;
    return *token;
}

static inline void VCAPublishLiveState(VCALiveState state) {
    static int token;
    if (!VCAStateToken(VoiceToneLiveStateName, &token)) return;
    const uint64_t pitch = (uint64_t)((state.pitch + 12.0f) * 100.0f + 0.5f);
    const uint64_t formant = (uint64_t)(state.formant * 1000.0f + 0.5f);
    notify_set_state(token, (state.enabled ? 1u : 0u) | (pitch << 8) | (formant << 24));
}

static inline VCALiveState VCAReadLiveState(void) {
    static int token;
    VCALiveState state = {NO, VoiceToneDefaultLivePitch, VoiceToneDefaultLiveFormant};
    uint64_t raw = 0;
    if (!VCAStateToken(VoiceToneLiveStateName, &token) ||
        notify_get_state(token, &raw) != NOTIFY_STATUS_OK || raw == 0) return state;
    state.enabled = (raw & 1u) != 0;
    state.pitch = (float)((raw >> 8) & 0xffffu) / 100.0f - 12.0f;
    state.formant = (float)((raw >> 24) & 0xffffu) / 1000.0f;
    return state;
}

static inline VCALiveState VCALiveStateFromDefaults(NSUserDefaults *defaults) {
    VCALiveState state = {[defaults boolForKey:@"liveEnabled"],
                          VoiceToneDefaultLivePitch, VoiceToneDefaultLiveFormant};
    if ([defaults objectForKey:@"livePitch"]) state.pitch = [defaults floatForKey:@"livePitch"];
    if ([defaults objectForKey:@"liveFormant"]) state.formant = [defaults floatForKey:@"liveFormant"];
    state.pitch = MIN(MAX(state.pitch, 0.f), 12.f);
    state.formant = MIN(MAX(state.formant, 1.f), 1.35f);
    return state;
}
