#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface VCASettings : NSObject
+ (BOOL)isEnabled;
+ (void)setEnabled:(BOOL)enabled;
+ (BOOL)isLiveEnabled;
+ (void)setLiveEnabled:(BOOL)enabled;
+ (float)livePitch;
+ (float)liveFormant;
+ (void)setLivePitch:(float)pitch formant:(float)formant;
+ (NSTimeInterval)lastConversionTime;
+ (NSString *)selectedVoiceKey;
+ (void)setSelectedVoiceKey:(NSString *)voiceKey;
+ (nullable NSString *)selectedRVCModelPath;
+ (void)setSelectedRVCModelPath:(nullable NSString *)modelPath;
+ (float)rvcPitch;
+ (void)setRVCPitch:(float)pitch;
+ (float)rvcIndexRate;
+ (void)setRVCIndexRate:(float)indexRate;
+ (float)rvcProtect;
+ (void)setRVCProtect:(float)protect;
+ (NSString *)rvcF0Method;
+ (void)setRVCF0Method:(NSString *)method;
+ (nullable NSString *)rvcEngineState;
+ (void)setRVCEngineState:(nullable NSString *)state;
+ (void)postSettingsChangedNotification;
@end

NS_ASSUME_NONNULL_END
