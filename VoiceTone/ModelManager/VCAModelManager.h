#import <Foundation/Foundation.h>

@class VCAModelMetadata;
@class VCAVoiceProcessor;

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, VCAModelState) {
    VCAModelStateEngineNotInitialized,
    VCAModelStateModelMissing,
    VCAModelStateModelInvalid,
    VCAModelStateModelLoading,
    VCAModelStateEngineInitializing,
    VCAModelStateReady,
    VCAModelStateActive,
    VCAModelStateProcessingError,
    VCAModelStateUnsupportedApplication
};

@interface VCAModelManager : NSObject
@property (nonatomic, readonly) VCAModelState state;
@property (nonatomic, readonly, nullable) NSError *lastError;
@property (nonatomic, readonly, nullable) VCAModelMetadata *currentMetadata;
@property (nonatomic, readonly, nullable) VCAVoiceProcessor *currentProcessor;

+ (instancetype)sharedManager;
- (NSArray<NSString *> *)scanModelsInDirectory:(nullable NSURL *)directory;
- (nullable NSString *)findIndexForModelAtPath:(NSString *)modelPath;
- (nullable NSString *)findIndexForModelAtPath:(NSString *)modelPath
                                          error:(NSError * _Nullable * _Nullable)error;
- (nullable NSString *)findHubertForModelAtPath:(NSString *)modelPath
                                          error:(NSError * _Nullable * _Nullable)error;
- (nullable NSString *)findF0DependencyForModelAtPath:(NSString *)modelPath
                                                 error:(NSError * _Nullable * _Nullable)error;
- (BOOL)importModelAtURL:(NSURL *)sourceURL
                    error:(NSError * _Nullable * _Nullable)error;
- (nullable VCAModelMetadata *)probeModelAtPath:(NSString *)modelPath
                                           error:(NSError * _Nullable * _Nullable)error;
- (nullable VCAVoiceProcessor *)loadModelPath:(NSString *)modelPath
                                        error:(NSError * _Nullable * _Nullable)error;
- (void)unloadCurrentModel;
- (BOOL)selectModelPath:(NSString *)modelPath error:(NSError * _Nullable * _Nullable)error;
- (nullable NSString *)selectedModelPath;
- (void)setProcessingError:(NSError *)error;
- (void)setActive:(BOOL)active;
- (void)setUnsupportedApplication:(BOOL)unsupported;
- (NSString *)humanReadableState;
@end

NS_ASSUME_NONNULL_END
