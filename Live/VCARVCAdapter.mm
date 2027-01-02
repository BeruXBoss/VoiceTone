#import "VCAVoiceProcessor.h"
#import "VoiceTone/ModelManager/VCAModelManager.h"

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
    return [self initWithSynthModelPath:synthModelPath
                         hubertModelPath:hubertModelPath
                          rmvpeModelPath:rmvpeModelPath
                            sampleRateHz:48000
                                   error:error];
}

- (nullable instancetype)initWithSynthModelPath:(NSString *)synthModelPath
                                 hubertModelPath:(NSString *)hubertModelPath
                                  rmvpeModelPath:(nullable NSString *)rmvpeModelPath
                                    sampleRateHz:(int32_t)sampleRateHz
                                           error:(NSError * _Nullable * _Nullable)error {
    self = [super init];
    if (!self) return nil;
    if (synthModelPath.length == 0 || hubertModelPath.length == 0 ||
        sampleRateHz < RVCN_MIN_SAMPLE_RATE || sampleRateHz > RVCN_MAX_SAMPLE_RATE) {
        if (error) *error = VCARVCMakeError(RVCN_ERR_ARG,
                                           "Synth, HuBERT, and a supported sample rate are required.");
        return nil;
    }

    rvcn_stream_config config;
    rvcn_stream_config_init(&config);
    config.backend = RVCN_BACKEND_CPU;
    config.synth_path = synthModelPath.fileSystemRepresentation;
    config.hubert_path = hubertModelPath.fileSystemRepresentation;
    config.rmvpe_path = rmvpeModelPath.fileSystemRepresentation;
    config.in_sample_rate = sampleRateHz;
    config.out_sample_rate = sampleRateHz;
    config.threads = 2;
    config.lite_mode = RVCN_LITE_MODE_1;
    NSString *indexPath =
        [[VCAModelManager sharedManager] findIndexForModelAtPath:synthModelPath];
    config.index_path = indexPath.fileSystemRepresentation;

    NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:@"com.beruxboss.voicetone"];
    config.pitch_shift = [defaults floatForKey:@"rvcPitch"];
    config.index_ratio = [defaults floatForKey:@"rvcIndexRate"];
    config.protect = [defaults objectForKey:@"rvcProtect"]
        ? [defaults floatForKey:@"rvcProtect"] : 0.5f;
    NSString *f0Method = [defaults stringForKey:@"rvcF0Method"];
    config.f0_mode = [f0Method isEqualToString:@"full"] ? RVCN_F0_FULL : RVCN_F0_ROLLING;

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

- (BOOL)processMonoFloatInput:(const float *)input
                 sampleCount:(int32_t)inputSampleCount
                      output:(float *)output
              outputCapacity:(int32_t)outputCapacity
              samplesWritten:(int32_t *)samplesWritten
                       error:(NSError **)error {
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

- (BOOL)resetWithError:(NSError **)error {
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

- (BOOL)resetStreamError:(NSError **)error {
    return [self resetWithError:error];
}

- (BOOL)setPitchShiftSemitones:(float)semitones error:(NSError **)error {
    if (!_stream || semitones < -48.f || semitones > 48.f) {
        if (error) *error = VCARVCMakeError(RVCN_ERR_ARG, "Pitch must be within -48 to 48 semitones.");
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

- (BOOL)setIndexRatio:(float)indexRatio protect:(float)protect error:(NSError **)error {
    if (!_stream || indexRatio < 0.f || indexRatio > 1.f || protect < 0.f || protect > 0.5f) {
        if (error) *error = VCARVCMakeError(RVCN_ERR_ARG, "Invalid RVC index ratio or protect value.");
        return NO;
    }
    const int result = rvcn_stream_set_index(_stream, indexRatio, protect);
    if (result != RVCN_OK) {
        if (error) *error = VCARVCMakeError(result, rvcn_last_error(NULL));
        return NO;
    }
    if (error) *error = nil;
    return YES;
}

- (BOOL)getStreamInfo:(void *)info error:(NSError **)error {
    if (!_stream || !info) {
        if (error) *error = VCARVCMakeError(RVCN_ERR_ARG, "Invalid RVC stream info request.");
        return NO;
    }
    const int result = rvcn_stream_get_info(_stream, static_cast<rvcn_stream_info *>(info));
    if (result != RVCN_OK) {
        if (error) *error = VCARVCMakeError(result, rvcn_last_error(NULL));
        return NO;
    }
    if (error) *error = nil;
    return YES;
}

- (void *)nativeStream {
    return _stream;
}

- (void *)nativeStreamOpaque {
    return [self nativeStream];
}

@end
