#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface VCASettings : NSObject
+ (BOOL)isEnabled;
+ (void)setEnabled:(BOOL)enabled;
+ (BOOL)isLiveEnabled;
+ (void)setLiveEnabled:(BOOL)enabled;
+ (NSString *)selectedVoiceKey;
+ (void)setSelectedVoiceKey:(NSString *)voiceKey;
+ (void)postSettingsChangedNotification;
@end

NS_ASSUME_NONNULL_END
