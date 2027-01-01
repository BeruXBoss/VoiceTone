#import "VCAModelManager.h"
#import "VCAModelMetadata.h"
#import "VCAPathHelper.h"
#import "Live/VCAVoiceProcessor.h"
#include "rvcn/rvcn.h"
#include <cstring>

@interface VCAModelManager ()
@property (nonatomic, readwrite) VCAModelState state;
@property (nonatomic, readwrite, nullable) NSError *lastError;
@property (nonatomic, readwrite, nullable) VCAModelMetadata *currentMetadata;
@property (nonatomic, readwrite, nullable) VCAVoiceProcessor *currentProcessor;
@end

@implementation VCAModelManager

+ (instancetype)sharedManager {
    static VCAModelManager *manager;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        manager = [VCAModelManager new];
        manager.state = VCAModelStateEngineNotInitialized;
    });
    return manager;
}

- (NSArray<NSString *> *)scanModelsInDirectory:(nullable NSURL *)directory {
    NSURL *root = directory;
    if (!root) root = [VCAPathHelper voiceToneModelsURL];
    if (!root) return @[];

    NSFileManager *manager = NSFileManager.defaultManager;
    NSMutableArray<NSString *> *paths = [NSMutableArray array];
    NSError *error = nil;
    NSArray<NSURL *> *files = [manager contentsOfDirectoryAtURL:root
                                     includingPropertiesForKeys:@[NSURLIsRegularFileKey, NSURLFileSizeKey]
                                                        options:NSDirectoryEnumerationSkipsHiddenFiles
                                                          error:&error];
    if (error) return @[];
    for (NSURL *file in files) {
        if ([file.pathExtension.lowercaseString isEqualToString:@"pth"]) {
            [paths addObject:file.path];
        }
    }
    return [paths copy];
}

- (nullable VCAModelMetadata *)probeModelAtPath:(NSString *)modelPath
                                           error:(NSError * _Nullable * _Nullable)error {
    if (modelPath.length == 0) {
        self.state = VCAModelStateModelMissing;
        if (error) *error = [NSError errorWithDomain:@"com.beruxboss.voicetone.models"
                                                code:-1
                                            userInfo:@{NSLocalizedDescriptionKey:@"No RVC model selected."}];
        self.lastError = error ? *error : nil;
        return nil;
    }
    if (![NSFileManager.defaultManager fileExistsAtPath:modelPath]) {
        self.state = VCAModelStateModelMissing;
        if (error) *error = [NSError errorWithDomain:@"com.beruxboss.voicetone.models"
                                                code:-2
                                            userInfo:@{NSLocalizedDescriptionKey:@"RVC model file is missing."}];
        self.lastError = error ? *error : nil;
        return nil;
    }
    rvcn_model_info probe;
    memset(&probe, 0, sizeof probe);
    int result = rvcn_probe_model(modelPath.fileSystemRepresentation, &probe);
    if (result != RVCN_OK) {
        self.state = VCAModelStateModelInvalid;
        const char *message = rvcn_last_error(NULL);
        NSString *description = message && message[0]
            ? [NSString stringWithUTF8String:message]
            : @"RVC model format is invalid or unsupported.";
        if (error) *error = [NSError errorWithDomain:@"com.beruxboss.voicetone.models"
                                                code:result
                                            userInfo:@{NSLocalizedDescriptionKey:description}];
        self.lastError = error ? *error : nil;
        return nil;
    }

    VCAModelMetadata *metadata =
        [VCAModelMetadata readFromAdjacentJSONForModelPath:modelPath]
        ?: [VCAModelMetadata unknownForModelPath:modelPath];
    metadata.sampleRate = [NSString stringWithFormat:@"%d Hz", probe.sample_rate];
    NSString *embedder = @"Unknown";
    switch (probe.embedder) {
        case RVCN_EMBEDDER_CONTENTVEC: embedder = @"ContentVec"; break;
        case RVCN_EMBEDDER_CHINESE_HUBERT_BASE: embedder = @"Chinese HuBERT Base"; break;
        case RVCN_EMBEDDER_JAPANESE_HUBERT_BASE: embedder = @"Japanese HuBERT Base"; break;
        case RVCN_EMBEDDER_KOREAN_HUBERT_BASE: embedder = @"Korean HuBERT Base"; break;
        case RVCN_EMBEDDER_SPIN: embedder = @"SPIN"; break;
        case RVCN_EMBEDDER_SPIN_V2: embedder = @"SPIN v2"; break;
        default: embedder = @"Unknown"; break;
    }
    NSMutableArray *dependencies = [NSMutableArray array];
    NSString *directory = modelPath.stringByDeletingLastPathComponent;
    NSDirectoryEnumerator *enumerator =
        [NSFileManager.defaultManager enumeratorAtURL:[NSURL fileURLWithPath:directory]
                          includingPropertiesForKeys:nil
                                             options:NSDirectoryEnumerationSkipsHiddenFiles
                                        errorHandler:nil];
    for (NSURL *file in enumerator) {
        NSString *name = file.lastPathComponent.lowercaseString;
        if ([name containsString:@"hubert"] || [name containsString:@"contentvec"]) {
            [dependencies addObject:file.path];
        }
        if ([name containsString:@"rmvpe"] || [name containsString:@"astraf0"]) {
            [dependencies addObject:file.path];
        }
        if ([name hasSuffix:@".index"]) [dependencies addObject:file.path];
    }
    metadata.dependencies = [dependencies copy];
    metadata.compatibility = probe.has_f0
        ? [NSString stringWithFormat:@"F0 model; %@; %@", embedder,
             probe.vocoder == RVCN_VOCODER_REFINEGAN ? @"RefineGAN" : @"HiFiGAN"]
        : [NSString stringWithFormat:@"No-F0 model; %@; %@", embedder,
           probe.vocoder == RVCN_VOCODER_REFINEGAN ? @"RefineGAN" : @"HiFiGAN"];
    self.currentMetadata = metadata;
    self.lastError = nil;
    self.state = VCAModelStateEngineInitializing;
    if (error) *error = nil;
    return metadata;
}

- (nullable VCAVoiceProcessor *)loadModelPath:(NSString *)modelPath
                                        error:(NSError * _Nullable * _Nullable)error {
    NSError *probeError = nil;
    VCAModelMetadata *metadata = [self probeModelAtPath:modelPath error:&probeError];
    if (!metadata) {
        if (error) *error = probeError;
        return nil;
    }
    self.state = VCAModelStateModelLoading;

    NSString *hubertPath = nil;
    NSString *rmvpePath = nil;
    NSString *modelDirectory = modelPath.stringByDeletingLastPathComponent;
    NSDirectoryEnumerator *enumerator =
        [NSFileManager.defaultManager enumeratorAtURL:[NSURL fileURLWithPath:modelDirectory]
                          includingPropertiesForKeys:nil
                                             options:NSDirectoryEnumerationSkipsHiddenFiles
                                        errorHandler:nil];
    for (NSURL *file in enumerator) {
        NSString *name = file.lastPathComponent.lowercaseString;
        if (!hubertPath && ([name containsString:@"hubert"] || [name containsString:@"contentvec"]))
            hubertPath = file.path;
        if (!rmvpePath && ([name containsString:@"rmvpe"] || [name containsString:@"astraf0"]))
            rmvpePath = file.path;
    }
    if (!hubertPath) {
        self.state = VCAModelStateModelInvalid;
        if (error) *error = [NSError errorWithDomain:@"com.beruxboss.voicetone.models"
                                                code:-3
                                            userInfo:@{NSLocalizedDescriptionKey:
                                                           @"HuBERT/ContentVec dependency is missing."}];
        self.lastError = error ? *error : nil;
        return nil;
    }

    NSError *nativeError = nil;
    VCAVoiceProcessor *processor =
        [[VCAVoiceProcessor alloc] initWithSynthModelPath:modelPath
                                           hubertModelPath:hubertPath
                                            rmvpeModelPath:rmvpePath
                                                     error:&nativeError];
    if (!processor) {
        self.state = VCAModelStateModelInvalid;
        if (error) *error = nativeError;
        self.lastError = nativeError;
        return nil;
    }
    self.currentProcessor = processor;
    self.currentMetadata = metadata;
    self.lastError = nil;
    self.state = VCAModelStateReady;
    if (error) *error = nil;
    return processor;
}

- (void)unloadCurrentModel {
    self.currentProcessor = nil;
    self.currentMetadata = nil;
    self.state = VCAModelStateEngineNotInitialized;
    self.lastError = nil;
}

- (BOOL)selectModelPath:(NSString *)modelPath error:(NSError * _Nullable * _Nullable)error {
    [self unloadCurrentModel];
    VCAVoiceProcessor *processor = [self loadModelPath:modelPath error:error];
    if (!processor) return NO;
    NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:@"com.beruxboss.voicetone"];
    [defaults setObject:modelPath forKey:@"rvcSelectedModelPath"];
    [defaults synchronize];
    return YES;
}

- (nullable NSString *)selectedModelPath {
    NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:@"com.beruxboss.voicetone"];
    return [defaults stringForKey:@"rvcSelectedModelPath"];
}

- (void)setProcessingError:(NSError *)error {
    self.lastError = error;
    self.state = VCAModelStateProcessingError;
}

- (void)setActive:(BOOL)active {
    if (active && self.currentProcessor) {
        self.state = VCAModelStateActive;
    } else if (self.lastError) {
        self.state = VCAModelStateProcessingError;
    }
}

- (void)setUnsupportedApplication:(BOOL)unsupported {
    if (unsupported) self.state = VCAModelStateUnsupportedApplication;
}

- (NSString *)humanReadableState {
    switch (self.state) {
        case VCAModelStateEngineNotInitialized: return @"Engine Not Initialized";
        case VCAModelStateModelMissing: return @"Model Missing";
        case VCAModelStateModelInvalid: return @"Model Invalid";
        case VCAModelStateModelLoading: return @"Model Loading";
        case VCAModelStateEngineInitializing: return @"Engine Initializing";
        case VCAModelStateReady: return @"Ready";
        case VCAModelStateActive: return @"Active";
        case VCAModelStateProcessingError: return @"Processing Error";
        case VCAModelStateUnsupportedApplication: return @"Unsupported Application";
    }
}

@end
