#import <Foundation/Foundation.h>

#ifndef VOICE_TONE_SETTINGS_H
#define VOICE_TONE_SETTINGS_H

#define VoiceTonePreferencesDomain @"com.beruxboss.voicetone"
#define VoiceToneEnabledKey @"enabled"
#define VoiceToneSelectedVoiceKey @"selectedVoiceKey"
#define VoiceToneDefaultVoiceKey @"nv4"
#define VoiceTonePreferencesChangedNotification @"com.beruxboss.voicetone.settingschanged"

static inline NSDictionary<NSString *, NSDictionary *> *VoiceToneProfiles(void) {
    static NSDictionary *profiles;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        profiles = @{
            @"nv1": @{@"name": @"Tự nhiên", @"pitch": @1.10, @"rate": @0.50},
            @"nv2": @{@"name": @"Ngọt ngào", @"pitch": @1.20, @"rate": @0.475},
            @"nv3": @{@"name": @"Trong trẻo", @"pitch": @1.30, @"rate": @0.50},
            @"nv4": @{@"name": @"Dịu dàng", @"pitch": @1.05, @"rate": @0.425}
        };
    });
    return profiles;
}

#endif
