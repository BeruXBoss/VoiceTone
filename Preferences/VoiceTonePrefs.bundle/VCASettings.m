#import "VCASettings.h"
#import <CoreFoundation/CoreFoundation.h>

static NSString * const VCASettingsDomain = @"com.beruxboss.voicetone";
static NSString * const VCAEnabledKey = @"enabled";
static NSString * const VCALiveEnabledKey = @"liveEnabled";
static NSString * const VCASelectedVoiceKey = @"selectedVoiceKey";
static CFStringRef const VCADarwinNotification = CFSTR("com.beruxboss.voicetone.settingschanged");

static NSArray<NSString *> *VCAValidVoiceKeys(void) {
    return @[@"nv1", @"nv2", @"nv3", @"nv4"];
}

@implementation VCASettings

+ (NSUserDefaults *)defaults {
    return [[NSUserDefaults alloc] initWithSuiteName:VCASettingsDomain];
}

+ (BOOL)isEnabled {
    NSUserDefaults *defaults = [self defaults];
    if (![defaults objectForKey:VCAEnabledKey]) return YES;
    return [defaults boolForKey:VCAEnabledKey];
}

+ (void)setEnabled:(BOOL)enabled {
    [[self defaults] setBool:enabled forKey:VCAEnabledKey];
    [self postSettingsChangedNotification];
}

+ (BOOL)isLiveEnabled {
    return [[self defaults] boolForKey:VCALiveEnabledKey];
}

+ (void)setLiveEnabled:(BOOL)enabled {
    [[self defaults] setBool:enabled forKey:VCALiveEnabledKey];
    [self postSettingsChangedNotification];
}

+ (NSString *)selectedVoiceKey {
    id value = [[self defaults] objectForKey:VCASelectedVoiceKey];
    if (![value isKindOfClass:NSString.class] || ![VCAValidVoiceKeys() containsObject:value]) {
        return @"nv4";
    }
    return value;
}

+ (void)setSelectedVoiceKey:(NSString *)voiceKey {
    if (![voiceKey isKindOfClass:NSString.class] ||
        ![VCAValidVoiceKeys() containsObject:voiceKey]) return;
    [[self defaults] setObject:voiceKey forKey:VCASelectedVoiceKey];
    [self postSettingsChangedNotification];
}

+ (void)postSettingsChangedNotification {
    CFNotificationCenterPostNotification(
        CFNotificationCenterGetDarwinNotifyCenter(),
        VCADarwinNotification,
        NULL,
        NULL,
        YES
    );
}

@end
