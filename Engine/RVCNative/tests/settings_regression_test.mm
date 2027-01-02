#import <Foundation/Foundation.h>
#import <CoreFoundation/CoreFoundation.h>
#import "Tweak/VoiceSettings.h"
#import "Preferences/VoiceTonePrefs.bundle/VCASettings.h"

#include <cmath>
#include <cstdio>
#include <atomic>
#include <chrono>
#include <thread>

static std::atomic<int> notifications{0};
static int settingsObserverToken;
static void settingsChanged(CFNotificationCenterRef center, void *observer,
                            CFStringRef name, const void *object, CFDictionaryRef userInfo) {
    notifications.fetch_add(1, std::memory_order_release);
}

static bool expect(bool condition, const char *name) {
    std::fprintf(stderr, "%s: %s\n", condition ? "PASS" : "FAIL", name);
    return condition;
}

static bool waitForNotificationCount(int expected) {
    const auto deadline = std::chrono::steady_clock::now() + std::chrono::seconds(2);
    while (notifications.load(std::memory_order_acquire) < expected &&
           std::chrono::steady_clock::now() < deadline) {
        CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0.01, true);
        std::this_thread::sleep_for(std::chrono::milliseconds(1));
    }
    return notifications.load(std::memory_order_acquire) >= expected;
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
        int expectedNotifications = 0;
        for (NSString *key in @[@"nv1", @"nv2", @"nv3", @"nv4"]) {
            [VCASettings setSelectedVoiceKey:key];
            ++expectedNotifications;
            passed &= expect(waitForNotificationCount(expectedNotifications),
                             "voice setting mutation posts Darwin notification");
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
        ++expectedNotifications;
        passed &= expect(waitForNotificationCount(expectedNotifications),
                         "enabled setting mutation posts Darwin notification");

        passed &= expect(![VCASettings isLiveEnabled], "Live Voice defaults to off");
        [VCASettings setLiveEnabled:YES];
        ++expectedNotifications;
        passed &= expect([VCASettings isLiveEnabled], "Live Voice can be switched on");
        passed &= expect(waitForNotificationCount(expectedNotifications),
                         "Live Voice setter posts Darwin notification");
        [VCASettings setLivePitch:8.5f formant:1.22f];
        ++expectedNotifications;
        passed &= expect(fabsf([VCASettings livePitch] - 8.5f) < 0.001f &&
                         fabsf([VCASettings liveFormant] - 1.22f) < 0.001f,
                         "live voice parameters persist");
        [VCASettings setLiveEnabled:NO];
        ++expectedNotifications;
        CFNotificationCenterRemoveObserver(CFNotificationCenterGetDarwinNotifyCenter(),
                                           &settingsObserverToken,
                                           CFSTR("com.beruxboss.voicetone.settingschanged"),
                                           NULL);
        [defaults removePersistentDomainForName:@"com.beruxboss.voicetone"];
        return passed ? 0 : 1;
    }
}
