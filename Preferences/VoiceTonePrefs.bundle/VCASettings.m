#import "VCASettings.h"
#import <CoreFoundation/CoreFoundation.h>
#import "Tweak/VCALiveState.h"

static NSString * const VCASettingsDomain = @"com.beruxboss.voicetone";
static NSString * const VCAEnabledKey = @"enabled";
static NSString * const VCALiveEnabledKey = @"liveEnabled";
static NSString * const VCASelectedVoiceKey = @"selectedVoiceKey";
static NSString * const VCARVCSelectedModelPathKey = @"rvcSelectedModelPath";
static NSString * const VCARVCPitchKey = @"rvcPitch";
static NSString * const VCARVCIndexRateKey = @"rvcIndexRate";
static NSString * const VCARVCProtectKey = @"rvcProtect";
static NSString * const VCARVCF0MethodKey = @"rvcF0Method";
static NSString * const VCARVCEngineStateKey = @"rvcEngineState";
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
    [self publishLiveState];
}

+ (float)livePitch {
    return VCALiveStateFromDefaults([self defaults]).pitch;
}

+ (float)liveFormant {
    return VCALiveStateFromDefaults([self defaults]).formant;
}

+ (void)setLivePitch:(float)pitch formant:(float)formant {
    [[self defaults] setFloat:pitch forKey:@"livePitch"];
    [[self defaults] setFloat:formant forKey:@"liveFormant"];
    [self publishLiveState];
}

+ (void)publishLiveState {
    VCAPublishLiveState(VCALiveStateFromDefaults([self defaults]));
    [self postSettingsChangedNotification];
}

+ (NSTimeInterval)lastConversionTime {
    static int token;
    uint64_t value = 0;
    if (VCAStateToken(VoiceToneProcessedStateName, &token)) notify_get_state(token, &value);
    return (NSTimeInterval)value;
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

+ (nullable NSString *)selectedRVCModelPath {
    return [[self defaults] stringForKey:VCARVCSelectedModelPathKey];
}

+ (void)setSelectedRVCModelPath:(nullable NSString *)modelPath {
    NSUserDefaults *defaults = [self defaults];
    if (modelPath.length > 0) [defaults setObject:modelPath forKey:VCARVCSelectedModelPathKey];
    else [defaults removeObjectForKey:VCARVCSelectedModelPathKey];
    [self postSettingsChangedNotification];
}

+ (float)rvcPitch {
    id value = [[self defaults] objectForKey:VCARVCPitchKey];
    return value ? MIN(MAX([[self defaults] floatForKey:VCARVCPitchKey], -48.f), 48.f) : 0.f;
}

+ (void)setRVCPitch:(float)pitch {
    pitch = MIN(MAX(pitch, -48.f), 48.f);
    [[self defaults] setFloat:pitch forKey:VCARVCPitchKey];
    [self postSettingsChangedNotification];
}

+ (float)rvcIndexRate {
    id value = [[self defaults] objectForKey:VCARVCIndexRateKey];
    return value ? MIN(MAX([[self defaults] floatForKey:VCARVCIndexRateKey], 0.f), 1.f) : 0.f;
}

+ (void)setRVCIndexRate:(float)indexRate {
    indexRate = MIN(MAX(indexRate, 0.f), 1.f);
    [[self defaults] setFloat:indexRate forKey:VCARVCIndexRateKey];
    [self postSettingsChangedNotification];
}

+ (float)rvcProtect {
    id value = [[self defaults] objectForKey:VCARVCProtectKey];
    return value ? MIN(MAX([[self defaults] floatForKey:VCARVCProtectKey], 0.f), 0.5f) : 0.5f;
}

+ (void)setRVCProtect:(float)protect {
    protect = MIN(MAX(protect, 0.f), 0.5f);
    [[self defaults] setFloat:protect forKey:VCARVCProtectKey];
    [self postSettingsChangedNotification];
}

+ (NSString *)rvcF0Method {
    NSString *method = [[self defaults] stringForKey:VCARVCF0MethodKey];
    return [method isEqualToString:@"full"] ? @"full" : @"rolling";
}

+ (void)setRVCF0Method:(NSString *)method {
    if (![method isEqualToString:@"rolling"] && ![method isEqualToString:@"full"]) return;
    [[self defaults] setObject:method forKey:VCARVCF0MethodKey];
    [self postSettingsChangedNotification];
}

+ (nullable NSString *)rvcEngineState {
    return [[self defaults] stringForKey:VCARVCEngineStateKey];
}

+ (void)setRVCEngineState:(nullable NSString *)state {
    NSUserDefaults *defaults = [self defaults];
    if (state.length > 0) [defaults setObject:state forKey:VCARVCEngineStateKey];
    else [defaults removeObjectForKey:VCARVCEngineStateKey];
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
