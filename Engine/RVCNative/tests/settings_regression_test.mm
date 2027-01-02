#import <Foundation/Foundation.h>
#import <CoreFoundation/CoreFoundation.h>
#import "Tweak/VoiceSettings.h"
#import "Preferences/VoiceTonePrefs.bundle/VCASettings.h"

#include <cmath>
#include <cstdio>

static int notifications = 0;
static int settingsObserverToken;
static void settingsChanged(CFNotificationCenterRef center, void *observer,
                            CFStringRef name, const void *object, CFDictionaryRef userInfo) {
    ++notifications;
}

static bool expect(bool condition, const char *name) {
    std::fprintf(stderr, "%s: %s\n", condition ? "PASS" : "FAIL", name);
    return condition;
}

int main() {
    @autoreleasepool {
        bool passed = true;
        NSDictionary *profiles = VoiceToneProfiles();
        NSArray<NSString *> *keys = @[@"nv1", @"nv2", @"nv3", @"nv4"];
        const float pitches[] = {1.10f, 1.20f, 1.30f, 1.05f};
        const float rates[] = {0.50f, 0.475f, 0.50f, 0.425f};
        for (int i = 0; i < 4; ++i) {
            NSDictionary *profile = profiles[keys[i]];
            passed &= expect(profile &&
                             fabsf([profile[@"pitch"] floatValue] - pitches[i]) < 0.0001f &&
                             fabsf([profile[@"rate"] floatValue] - rates[i]) < 0.0001f,
                             "TTS voice profile values remain unchanged");
        }
        passed &= expect([VoiceToneDefaultVoiceKey isEqualToString:@"nv4"],
                         "nv4 remains the default profile");

        NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:@"com.beruxboss.voicetone"];
        [defaults removePersistentDomainForName:@"com.beruxboss.voicetone"];
        passed &= expect([[VCASettings selectedVoiceKey] isEqualToString:@"nv4"],
                         "missing voice setting defaults to nv4");

        CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(),
                                        &settingsObserverToken, settingsChanged,
                                        CFSTR("com.beruxboss.voicetone.settingschanged"),
                                        NULL, CFNotificationSuspensionBehaviorDeliverImmediately);
        for (NSString *key in @[@"nv1", @"nv2", @"nv3", @"nv4"]) {
            [VCASettings setSelectedVoiceKey:key];
            NSUserDefaults *reloaded = [[NSUserDefaults alloc]
                initWithSuiteName:@"com.beruxboss.voicetone"];
            passed &= expect([[reloaded stringForKey:@"selectedVoiceKey"] isEqualToString:key],
                             "selected voice persists in a fresh defaults instance");
        }
        NSString *lastValid = [VCASettings selectedVoiceKey];
        [VCASettings setSelectedVoiceKey:@"invalid"];
        passed &= expect([[VCASettings selectedVoiceKey] isEqualToString:lastValid],
                         "invalid voice key does not replace persisted profile");
        [VCASettings setEnabled:YES];

        [defaults setBool:YES forKey:@"liveEnabled"];
        passed &= expect(![VCASettings isLiveEnabled],
                         "persisted Live Voice true cannot enable runtime setting");
        [VCASettings setLiveEnabled:YES];
        passed &= expect(![VCASettings isLiveEnabled] &&
                         ![defaults boolForKey:@"liveEnabled"],
                         "setter forces persisted Live Voice false");
        passed &= expect(notifications >= 6,
                         "settings mutations post Darwin notification");
        CFNotificationCenterRemoveObserver(CFNotificationCenterGetDarwinNotifyCenter(),
                                           &settingsObserverToken,
                                           CFSTR("com.beruxboss.voicetone.settingschanged"),
                                           NULL);
        [defaults removePersistentDomainForName:@"com.beruxboss.voicetone"];
        return passed ? 0 : 1;
    }
}
