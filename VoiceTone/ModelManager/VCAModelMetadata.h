#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface VCAModelMetadata : NSObject
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *modelFileName;
@property (nonatomic, copy) NSString *author;
@property (nonatomic, copy) NSString *source;
@property (nonatomic, copy) NSString *license;
@property (nonatomic, copy) NSString *version;
@property (nonatomic, copy) NSString *modelType;
@property (nonatomic, copy) NSString *sampleRate;
@property (nonatomic, copy) NSArray<NSString *> *dependencies;
@property (nonatomic, copy) NSString *compatibility;

+ (instancetype)unknownForModelPath:(NSString *)modelPath;
+ (nullable instancetype)readFromAdjacentJSONForModelPath:(NSString *)modelPath;
- (BOOL)writeAdjacentForModelPath:(NSString *)modelPath error:(NSError * _Nullable * _Nullable)error;
- (NSDictionary *)dictionaryRepresentation;
@end

NS_ASSUME_NONNULL_END
