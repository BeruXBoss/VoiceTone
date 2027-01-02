#import <Foundation/Foundation.h>
#import <AVFoundation/AVFoundation.h>
#import <CoreFoundation/CoreFoundation.h>
#import <os/log.h>
#import "VoiceSettings.h"

static int gVoiceToneObserverToken;
static BOOL gVoiceToneEnabled = YES;
static NSString *gSelectedVoiceKey = @"nv4";
static float gVoiceTonePitch = 1.05f;
static float gVoiceToneRate = 0.425f;

static void VoiceToneReloadSettings(void) {
    @autoreleasepool {
        NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:VoiceTonePreferencesDomain];
        if (!defaults) return;

        id enabledValue = [defaults objectForKey:VoiceToneEnabledKey];
        gVoiceToneEnabled = enabledValue ? [defaults boolForKey:VoiceToneEnabledKey] : YES;

        id storedKey = [defaults objectForKey:VoiceToneSelectedVoiceKey];
        NSString *voiceKey = [storedKey isKindOfClass:NSString.class] ? storedKey : VoiceToneDefaultVoiceKey;
        NSDictionary *profiles = VoiceToneProfiles();
        if (!profiles[voiceKey]) voiceKey = VoiceToneDefaultVoiceKey;

        gSelectedVoiceKey = [voiceKey copy];
        NSDictionary *profile = profiles[gSelectedVoiceKey] ?: profiles[VoiceToneDefaultVoiceKey];
        gVoiceTonePitch = MIN(MAX([profile[@"pitch"] floatValue], 0.5f), 2.0f);
        gVoiceToneRate = MIN(MAX([profile[@"rate"] floatValue], AVSpeechUtteranceMinimumSpeechRate),
                             AVSpeechUtteranceMaximumSpeechRate);
    }
}

static void VoiceTonePreferencesChanged(CFNotificationCenterRef center, void *observer,
                                        CFStringRef name, const void *object,
                                        CFDictionaryRef userInfo) {
    VoiceToneReloadSettings();
}

%hook AVSpeechSynthesizer
- (void)speakUtterance:(AVSpeechUtterance *)utterance {
    os_log(OS_LOG_DEFAULT, "[VoiceTone] speakUtterance enabled=%{public}d voice=%{public}@ pitch=%{public}.3f rate=%{public}.3f",
           gVoiceToneEnabled, gSelectedVoiceKey, gVoiceTonePitch, gVoiceToneRate);
    if (gVoiceToneEnabled && utterance) {
        utterance.pitchMultiplier = gVoiceTonePitch;
        utterance.rate = gVoiceToneRate;
    }
    %orig;
}
%end

%ctor {
    @autoreleasepool {
        // The dylib loads into every UIKit app for Live Voice; TTS stays limited to these.
        NSArray *ttsApps = @[@"com.apple.Preferences", @"com.apple.VoiceMemos",
                             @"com.facebook.Messenger", @"com.hammerandchisel.discord",
                             @"vn.com.vng.zingalo"];
        if (![ttsApps containsObject:NSBundle.mainBundle.bundleIdentifier ?: @""]) return;
        %init;
        VoiceToneReloadSettings();
        os_log(OS_LOG_DEFAULT, "[VoiceTone] loaded process=%{public}@", NSProcessInfo.processInfo.processName);
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            &gVoiceToneObserverToken,
            VoiceTonePreferencesChanged,
            (__bridge CFStringRef)VoiceTonePreferencesChangedNotification,
            NULL,
            CFNotificationSuspensionBehaviorDeliverImmediately
        );
    }
}
