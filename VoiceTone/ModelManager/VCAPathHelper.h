#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface VCAPathHelper : NSObject
+ (nullable NSURL *)rootHideDocumentsURL;
+ (nullable NSURL *)voiceToneDataURL;
+ (nullable NSURL *)voiceToneModelsURL;
+ (nullable NSURL *)voiceToneMetadataURL;
+ (BOOL)ensureVoiceToneDirectoriesWithError:(NSError * _Nullable * _Nullable)error;
+ (NSArray<NSURL *> *)candidateRootDirectories;
@end

NS_ASSUME_NONNULL_END
