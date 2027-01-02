#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN

@class VCARingBuffer;
@class VCARVCWorker;

typedef NS_ENUM(NSInteger, VCAAudioPipelineState) {
    VCAAudioPipelineStateStopped,
    VCAAudioPipelineStateReady,
    VCAAudioPipelineStateActive,
    VCAAudioPipelineStateUnderrun,
    VCAAudioPipelineStateProcessingError,
    VCAAudioPipelineStateUnsupportedApplication
};

@interface VCAAudioPipeline : NSObject
@property (nonatomic, readonly) VCAAudioPipelineState state;
@property (nonatomic, readonly) VCARingBuffer *inputBuffer;
@property (nonatomic, readonly) VCARingBuffer *outputBuffer;
@property (nonatomic, readonly, nullable) NSError *lastError;

+ (instancetype)sharedPipeline;
- (BOOL)startWithSynthPath:(NSString *)synthPath
             hubertPath:(NSString *)hubertPath
              rmvpePath:(nullable NSString *)rmvpePath
              sampleRate:(int32_t)sampleRate
                   error:(NSError * _Nullable * _Nullable)error;
- (void)stop;
- (void)resetForRouteChange;
- (BOOL)setPitch:(float)pitch error:(NSError * _Nullable * _Nullable)error;
- (BOOL)setIndexRate:(float)indexRate protect:(float)protect error:(NSError * _Nullable * _Nullable)error;
- (void)markActive;
- (void)markProcessingError:(NSError *)error;
- (void)markUnsupportedApplication;
@end
NS_ASSUME_NONNULL_END
