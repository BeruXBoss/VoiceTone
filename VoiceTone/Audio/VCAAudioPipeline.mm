#import "VCAAudioPipeline.h"
#import "VCARingBuffer.h"
#import "VCARVCWorker.h"
#import "Live/VCAVoiceProcessor.h"
#import "../ModelManager/VCAModelManager.h"

@interface VCAAudioPipeline ()
@property (nonatomic, readwrite) VCAAudioPipelineState state;
@property (nonatomic, readwrite) VCARingBuffer *inputBuffer;
@property (nonatomic, readwrite) VCARingBuffer *outputBuffer;
@property (nonatomic, readwrite, nullable) NSError *lastError;
@property (nonatomic, strong, nullable) VCAVoiceProcessor *processor;
@property (nonatomic, strong, nullable) VCARVCWorker *worker;
@end

@implementation VCAAudioPipeline

+ (instancetype)sharedPipeline {
    static VCAAudioPipeline *pipeline;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        pipeline = [VCAAudioPipeline new];
        pipeline.inputBuffer = [[VCARingBuffer alloc] initWithCapacity:192000];
        pipeline.outputBuffer = [[VCARingBuffer alloc] initWithCapacity:192000];
        pipeline.state = VCAAudioPipelineStateStopped;
    });
    return pipeline;
}

- (BOOL)startWithSynthPath:(NSString *)synthPath
             hubertPath:(NSString *)hubertPath
              rmvpePath:(nullable NSString *)rmvpePath
              sampleRate:(int32_t)sampleRate
                   error:(NSError * _Nullable * _Nullable)error {
    if (self.worker) [self stop];
    if (synthPath.length == 0 || hubertPath.length == 0) {
        NSError *missingError = [NSError errorWithDomain:@"com.beruxboss.voicetone.audio"
                                                    code:-1
                                                userInfo:@{NSLocalizedDescriptionKey:@"RVC synth or HuBERT path is missing."}];
        if (error) *error = missingError;
        self.lastError = missingError;
        self.state = VCAAudioPipelineStateProcessingError;
        return NO;
    }

    NSError *nativeError = nil;
    VCAVoiceProcessor *processor =
        [[VCAVoiceProcessor alloc] initWithSynthModelPath:synthPath
                                           hubertModelPath:hubertPath
                                            rmvpeModelPath:rmvpePath
                                            sampleRateHz:sampleRate
                                                     error:&nativeError];
    if (!processor) {
        if (error) *error = nativeError;
        self.lastError = nativeError;
        self.state = VCAAudioPipelineStateProcessingError;
        [[VCAModelManager sharedManager] setProcessingError:nativeError];
        return NO;
    }

    [self.inputBuffer resetCounters];
    [self.outputBuffer resetCounters];
    self.processor = processor;
    self.worker = [[VCARVCWorker alloc] initWithProcessor:processor
                                             inputBuffer:self.inputBuffer
                                            outputBuffer:self.outputBuffer];
    if (!self.worker || ![self.worker start]) {
        NSError *workerError = self.worker.lastError ?: nativeError
            ?: [NSError errorWithDomain:@"com.beruxboss.voicetone.audio"
                                   code:-2
                               userInfo:@{NSLocalizedDescriptionKey:@"RVC worker could not start."}];
        if (error) *error = workerError;
        self.lastError = workerError;
        self.state = VCAAudioPipelineStateProcessingError;
        [[VCAModelManager sharedManager] setProcessingError:workerError];
        return NO;
    }
    self.lastError = nil;
    self.state = VCAAudioPipelineStateReady;
    return YES;
}

- (void)stop {
    [self.worker stop];
    self.worker = nil;
    self.processor = nil;
    self.state = VCAAudioPipelineStateStopped;
}

- (void)resetForRouteChange {
    [self.worker resetStream];
    [self.inputBuffer resetCounters];
    [self.outputBuffer resetCounters];
}

- (BOOL)setPitch:(float)pitch error:(NSError * _Nullable * _Nullable)error {
    if (pitch < -48.f || pitch > 48.f) {
        if (error) *error = [NSError errorWithDomain:@"com.beruxboss.voicetone.audio"
                                                code:-3
                                            userInfo:@{NSLocalizedDescriptionKey:@"Pitch must be within -48 to 48 semitones."}];
        return NO;
    }
    if (!self.worker) {
        if (error) *error = [NSError errorWithDomain:@"com.beruxboss.voicetone.audio"
                                                code:-5
                                            userInfo:@{NSLocalizedDescriptionKey:@"RVC worker is not running."}];
        return NO;
    }
    [self.worker setPitch:pitch
                indexRate:[[[NSUserDefaults alloc] initWithSuiteName:@"com.beruxboss.voicetone"] floatForKey:@"rvcIndexRate"]
                  protect:[[[NSUserDefaults alloc] initWithSuiteName:@"com.beruxboss.voicetone"] floatForKey:@"rvcProtect"]];
    if (error) *error = nil;
    return YES;
}

- (BOOL)setIndexRate:(float)indexRate protect:(float)protect error:(NSError * _Nullable * _Nullable)error {
    if (indexRate < 0.f || indexRate > 1.f || protect < 0.f || protect > 0.5f) {
        if (error) *error = [NSError errorWithDomain:@"com.beruxboss.voicetone.audio"
                                                code:-4
                                            userInfo:@{NSLocalizedDescriptionKey:@"Invalid index rate or protect value."}];
        return NO;
    }
    if (!self.worker) {
        if (error) *error = [NSError errorWithDomain:@"com.beruxboss.voicetone.audio"
                                                code:-5
                                            userInfo:@{NSLocalizedDescriptionKey:@"RVC worker is not running."}];
        return NO;
    }
    float pitch = [[[NSUserDefaults alloc] initWithSuiteName:@"com.beruxboss.voicetone"] floatForKey:@"rvcPitch"];
    [self.worker setPitch:pitch indexRate:indexRate protect:protect];
    if (error) *error = nil;
    return YES;
}

- (void)markActive {
    if (self.worker && self.worker.state != VCARVCWorkerStateError) {
        self.state = VCAAudioPipelineStateActive;
    }
}

- (void)markProcessingError:(NSError *)error {
    self.lastError = error;
    self.state = VCAAudioPipelineStateProcessingError;
}

- (void)markUnsupportedApplication {
    self.state = VCAAudioPipelineStateUnsupportedApplication;
}

@end
