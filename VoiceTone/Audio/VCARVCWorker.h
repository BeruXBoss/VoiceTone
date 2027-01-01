#import <Foundation/Foundation.h>

@class VCARingBuffer;
@class VCAVoiceProcessor;

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, VCARVCWorkerState) {
    VCARVCWorkerStateIdle,
    VCARVCWorkerStateLoading,
    VCARVCWorkerStateReady,
    VCARVCWorkerStateProcessing,
    VCARVCWorkerStateStopped,
    VCARVCWorkerStateError
};

@interface VCARVCWorker : NSObject
@property (nonatomic, readonly) VCARVCWorkerState state;
@property (nonatomic, readonly, nullable) NSError *lastError;
@property (nonatomic, readonly) uint64_t chunksProcessed;

- (nullable instancetype)initWithProcessor:(VCAVoiceProcessor *)processor
                              inputBuffer:(VCARingBuffer *)inputBuffer
                             outputBuffer:(VCARingBuffer *)outputBuffer
                            NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;
- (BOOL)start;
- (void)stop;
- (void)resetStream;
- (void)setPitch:(float)pitch indexRate:(float)indexRate protect:(float)protect;
@end

NS_ASSUME_NONNULL_END
