#import <Foundation/Foundation.h>
#include <stdint.h>

NS_ASSUME_NONNULL_BEGIN

@interface VCAVoiceProcessor : NSObject

- (nullable instancetype)initWithSynthModelPath:(NSString *)synthModelPath
                                 hubertModelPath:(NSString *)hubertModelPath
                                  rmvpeModelPath:(nullable NSString *)rmvpeModelPath
                                           error:(NSError * _Nullable * _Nullable)error
    NS_DESIGNATED_INITIALIZER;

- (instancetype)init NS_UNAVAILABLE;

- (BOOL)processMonoFloatInput:(const float * _Nullable)input
                 sampleCount:(int32_t)inputSampleCount
                      output:(float * _Nullable)output
              outputCapacity:(int32_t)outputCapacity
              samplesWritten:(int32_t * _Nullable)samplesWritten
                       error:(NSError * _Nullable * _Nullable)error;

- (BOOL)resetWithError:(NSError * _Nullable * _Nullable)error;
- (BOOL)setPitchShiftSemitones:(float)semitones
                         error:(NSError * _Nullable * _Nullable)error;

@end

NS_ASSUME_NONNULL_END
