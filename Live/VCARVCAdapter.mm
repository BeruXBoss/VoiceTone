#import "VCAVoiceProcessor.h"

#include "rvcn/rvcn.h"

static NSString *const VCARVCErrorDomain = @"com.beruxboss.voicetone.RVCNative";

static NSError *VCARVCMakeError(int code, const char *message) {
    NSString *description = message ? [NSString stringWithUTF8String:message] : nil;
    if (description.length == 0) description = @"RVC Native operation failed.";
    return [NSError errorWithDomain:VCARVCErrorDomain
                               code:code
                           userInfo:@{NSLocalizedDescriptionKey: description}];
}

@interface VCAVoiceProcessor () {
    rvcn_stream *_stream;
}
@end

@implementation VCAVoiceProcessor

- (nullable instancetype)initWithSynthModelPath:(NSString *)synthModelPath
                                 hubertModelPath:(NSString *)hubertModelPath
                                  rmvpeModelPath:(nullable NSString *)rmvpeModelPath
                                           error:(NSError * _Nullable * _Nullable)error {
    self = [super init];
    if (!self) return nil;
    if (synthModelPath.length == 0 || hubertModelPath.length == 0) {
        if (error) *error = VCARVCMakeError(RVCN_ERR_ARG, "Synth and HuBERT model paths are required.");
        return nil;
    }

    rvcn_stream_config config;
    rvcn_stream_config_init(&config);
    config.backend = RVCN_BACKEND_CPU;
    config.synth_path = synthModelPath.fileSystemRepresentation;
    config.hubert_path = hubertModelPath.fileSystemRepresentation;
    config.rmvpe_path = rmvpeModelPath.fileSystemRepresentation;

    const int result = rvcn_stream_create(&config, &_stream);
    if (result != RVCN_OK || !_stream) {
        if (error) *error = VCARVCMakeError(result, rvcn_last_error(NULL));
        return nil;
    }
    return self;
}

- (void)dealloc {
    if (_stream) rvcn_stream_destroy(_stream);
}

- (BOOL)processMonoFloatInput:(const float * _Nullable)input
                 sampleCount:(int32_t)inputSampleCount
                      output:(float * _Nullable)output
              outputCapacity:(int32_t)outputCapacity
              samplesWritten:(int32_t * _Nullable)samplesWritten
                       error:(NSError * _Nullable * _Nullable)error {
    if (!_stream || inputSampleCount < 0 || outputCapacity < 0 ||
        (inputSampleCount > 0 && !input) || (outputCapacity > 0 && !output) ||
        !samplesWritten) {
        if (error) *error = VCARVCMakeError(RVCN_ERR_ARG, "Invalid stream or audio buffer arguments.");
        return NO;
    }

    const int result = rvcn_stream_process(_stream, input, inputSampleCount,
                                           output, outputCapacity, samplesWritten);
    if (result != RVCN_OK) {
        if (error) *error = VCARVCMakeError(result, rvcn_last_error(NULL));
        return NO;
    }
    if (error) *error = nil;
    return YES;
}

- (BOOL)resetWithError:(NSError * _Nullable * _Nullable)error {
    if (!_stream) {
        if (error) *error = VCARVCMakeError(RVCN_ERR_ARG, "The stream is not initialized.");
        return NO;
    }
    const int result = rvcn_stream_reset(_stream);
    if (result != RVCN_OK) {
        if (error) *error = VCARVCMakeError(result, rvcn_last_error(NULL));
        return NO;
    }
    if (error) *error = nil;
    return YES;
}

- (BOOL)setPitchShiftSemitones:(float)semitones
                         error:(NSError * _Nullable * _Nullable)error {
    if (!_stream) {
        if (error) *error = VCARVCMakeError(RVCN_ERR_ARG, "The stream is not initialized.");
        return NO;
    }
    const int result = rvcn_stream_set_pitch_shift(_stream, semitones);
    if (result != RVCN_OK) {
        if (error) *error = VCARVCMakeError(result, rvcn_last_error(NULL));
        return NO;
    }
    if (error) *error = nil;
    return YES;
}

@end
