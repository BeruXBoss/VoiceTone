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

- (nullable NSArray<NSURL *> *)dependencyURLsForDirectory:(NSString *)directory {
    NSURL *root = [NSURL fileURLWithPath:directory];
    NSDirectoryEnumerator *enumerator =
        [NSFileManager.defaultManager enumeratorAtURL:root
                          includingPropertiesForKeys:@[NSURLIsRegularFileKey]
                                             options:NSDirectoryEnumerationSkipsHiddenFiles
                                        errorHandler:nil];
    if (!enumerator) return nil;
    NSMutableArray<NSURL *> *urls = [NSMutableArray array];
    for (NSURL *url in enumerator) {
        NSNumber *regular = nil;
        if ([url getResourceValue:&regular forKey:NSURLIsRegularFileKey error:nil] &&
            regular.boolValue) {
            [urls addObject:url];
        }
    }
    return urls;
}

- (nullable NSString *)findIndexForModelAtPath:(NSString *)modelPath {
    NSString *directory = modelPath.stringByDeletingLastPathComponent;
    NSString *stem = modelPath.lastPathComponent.stringByDeletingPathExtension.lowercaseString;
    NSArray<NSString *> *preferredNames = @[
        [stem stringByAppendingString:@".index"],
        [@"added_" stringByAppendingFormat:@"%@.index", stem],
        [@"index_" stringByAppendingFormat:@"%@.index", stem]
    ];
    NSArray<NSURL *> *urls = [self dependencyURLsForDirectory:directory];
    if (!urls) return nil;

    NSMutableArray<NSURL *> *indexes = [NSMutableArray array];
    for (NSURL *url in urls) {
        NSString *name = url.lastPathComponent.lowercaseString;
        if (![name hasSuffix:@".index"]) continue;
        if ([preferredNames containsObject:name]) {
            rvcn_index_info indexProbe;
            memset(&indexProbe, 0, sizeof indexProbe);
            if (rvcn_probe_index(url.path.fileSystemRepresentation, &indexProbe) == RVCN_OK) {
                return url.path;
            }
        }
        rvcn_index_info indexProbe;
        memset(&indexProbe, 0, sizeof indexProbe);
        if (rvcn_probe_index(url.path.fileSystemRepresentation, &indexProbe) == RVCN_OK) {
            [indexes addObject:url];
        }
    }
    if (indexes.count == 1) return indexes.firstObject.path;
    return nil;
}

- (nullable NSString *)findHubertForModelAtPath:(NSString *)modelPath
                                          error:(NSError * _Nullable * _Nullable)error {
    rvcn_model_info probe;
    memset(&probe, 0, sizeof probe);
    if (rvcn_probe_model(modelPath.fileSystemRepresentation, &probe) != RVCN_OK) {
        if (error) *error = [NSError errorWithDomain:@"com.beruxboss.voicetone.models"
                                                code:-10
                                            userInfo:@{NSLocalizedDescriptionKey:
                                                           @"RVC model probe failed."}];
        return nil;
    }
    NSString *directory = modelPath.stringByDeletingLastPathComponent;
    NSArray<NSURL *> *urls = [self dependencyURLsForDirectory:directory];
    NSArray<NSString *> *needles = nil;
    switch (probe.embedder) {
        case RVCN_EMBEDDER_CONTENTVEC: needles = @[@"contentvec"]; break;
        case RVCN_EMBEDDER_CHINESE_HUBERT_BASE: needles = @[@"chinese-hubert", @"chinese_hubert", @"chinese"]; break;
        case RVCN_EMBEDDER_JAPANESE_HUBERT_BASE: needles = @[@"japanese-hubert", @"japanese_hubert", @"japanese"]; break;
        case RVCN_EMBEDDER_KOREAN_HUBERT_BASE: needles = @[@"korean-hubert", @"korean_hubert", @"korean"]; break;
        case RVCN_EMBEDDER_SPIN: needles = @[@"spin"]; break;
        case RVCN_EMBEDDER_SPIN_V2: needles = @[@"spin-v2", @"spin_v2", @"spin"]; break;
        default: needles = @[@"hubert", @"contentvec"]; break;
    }
    NSMutableArray<NSURL *> *matches = [NSMutableArray array];
    for (NSURL *url in urls ?: @[]) {
        NSString *name = url.lastPathComponent.lowercaseString;
        for (NSString *needle in needles) {
            if ([name containsString:needle]) {
                [matches addObject:url];
                break;
            }
        }
    }
    if (matches.count == 1) return matches.firstObject.path;
    if (matches.count > 1) {
        if (error) *error = [NSError errorWithDomain:@"com.beruxboss.voicetone.models"
                                                code:-11
                                            userInfo:@{NSLocalizedDescriptionKey:
                                                           @"Multiple compatible HuBERT/ContentVec dependencies were found."}];
    } else if (error) {
        *error = [NSError errorWithDomain:@"com.beruxboss.voicetone.models"
                                    code:-12
                                userInfo:@{NSLocalizedDescriptionKey:
                                               @"A matching HuBERT/ContentVec dependency is missing."}];
    }
    return nil;
}

- (nullable NSString *)findF0DependencyForModelAtPath:(NSString *)modelPath
                                                 error:(NSError * _Nullable * _Nullable)error {
    rvcn_model_info probe;
    memset(&probe, 0, sizeof probe);
    if (rvcn_probe_model(modelPath.fileSystemRepresentation, &probe) != RVCN_OK) {
        if (error) *error = [NSError errorWithDomain:@"com.beruxboss.voicetone.models"
                                                code:-13
                                            userInfo:@{NSLocalizedDescriptionKey:@"RVC model probe failed."}];
        return nil;
    }
    if (!probe.has_f0) {
        if (error) *error = nil;
        return nil;
    }
    NSArray<NSURL *> *urls = [self dependencyURLsForDirectory:modelPath.stringByDeletingLastPathComponent];
    NSMutableArray<NSString *> *rmvpePaths = [NSMutableArray array];
    NSMutableArray<NSString *> *astraf0Paths = [NSMutableArray array];
    for (NSURL *url in urls ?: @[]) {
        NSString *name = url.lastPathComponent.lowercaseString;
        if ([name containsString:@"rmvpe"]) [rmvpePaths addObject:url.path];
        if ([name containsString:@"astraf0"]) [astraf0Paths addObject:url.path];
    }
    if (rmvpePaths.count + astraf0Paths.count > 1) {
        if (error) {
            *error = [NSError errorWithDomain:@"com.beruxboss.voicetone.models"
                                         code:-15
                                     userInfo:@{NSLocalizedDescriptionKey:
                                                    @"Multiple RMVPE/AstraF0 dependencies were found; the model is ambiguous."}];
        }
        return nil;
    }
    NSString *dependency = rmvpePaths.firstObject ?: astraf0Paths.firstObject;
    if (!dependency && error) {
        *error = [NSError errorWithDomain:@"com.beruxboss.voicetone.models"
                                    code:-14
                                userInfo:@{NSLocalizedDescriptionKey:
                                               @"This F0 model requires RMVPE or AstraF0."}];
    }
    return dependency;
}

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
    NSDirectoryEnumerator *enumerator =
        [manager enumeratorAtURL:root
     includingPropertiesForKeys:@[NSURLIsRegularFileKey, NSURLFileSizeKey]
                        options:NSDirectoryEnumerationSkipsHiddenFiles
                   errorHandler:^BOOL(NSURL * _Nonnull url, NSError * _Nonnull enumerationError) {
                       return YES;
                   }];
    for (NSURL *file in enumerator) {
        NSString *extension = file.pathExtension.lowercaseString;
        if ([extension isEqualToString:@"pth"] || [extension isEqualToString:@"pt"]) {
            [paths addObject:file.path];
        }
    }
    return [paths copy];
}

- (BOOL)importModelAtURL:(NSURL *)sourceURL
                    error:(NSError * _Nullable * _Nullable)error {
    NSString *sourceExtension = sourceURL.pathExtension.lowercaseString;
    if (!sourceURL ||
        !([sourceExtension isEqualToString:@"pth"] || [sourceExtension isEqualToString:@"pt"])) {
        if (error) *error = [NSError errorWithDomain:@"com.beruxboss.voicetone.models"
                                                code:-20
                                            userInfo:@{NSLocalizedDescriptionKey:@"Only RVC .pth or .pt model files can be imported."}];
        return NO;
    }

    NSError *directoryError = nil;
    if (![VCAPathHelper ensureVoiceToneDirectoriesWithError:&directoryError]) {
        if (error) *error = directoryError ?: [NSError errorWithDomain:@"com.beruxboss.voicetone.paths"
                                                                  code:-21
                                                              userInfo:@{NSLocalizedDescriptionKey:@"Unable to prepare VoiceTone directories."}];
        return NO;
    }
    NSURL *models = [VCAPathHelper voiceToneModelsURL];
    if (!models) {
        if (error) *error = [NSError errorWithDomain:@"com.beruxboss.voicetone.paths"
                                                code:-22
                                            userInfo:@{NSLocalizedDescriptionKey:@"Unable to resolve the VoiceTone Models directory."}];
        return NO;
    }

    NSURL *destination = [models URLByAppendingPathComponent:sourceURL.lastPathComponent];
    NSFileManager *fileManager = NSFileManager.defaultManager;
    if ([fileManager fileExistsAtPath:destination.path]) {
        if (error) *error = [NSError errorWithDomain:@"com.beruxboss.voicetone.models"
                                                code:-23
                                            userInfo:@{NSLocalizedDescriptionKey:
                                                           @"A model with this filename already exists. Existing files were not overwritten."}];
        return NO;
    }

    BOOL scoped = [sourceURL startAccessingSecurityScopedResource];
    NSError *copyError = nil;
    NSString *temporaryName =
        [NSString stringWithFormat:@".voice-tone-import-%@", NSUUID.UUID.UUIDString];
    NSURL *temporaryDirectory =
        [models URLByAppendingPathComponent:temporaryName isDirectory:YES];
    if (![fileManager createDirectoryAtURL:temporaryDirectory
               withIntermediateDirectories:YES
                                attributes:nil
                                     error:&copyError]) {
        if (scoped) [sourceURL stopAccessingSecurityScopedResource];
        if (error) *error = copyError ?: [NSError errorWithDomain:@"com.beruxboss.voicetone.models"
                                                             code:-24
                                                         userInfo:@{NSLocalizedDescriptionKey:@"Unable to create a temporary import directory."}];
        return NO;
    }

    NSURL *temporaryModel =
        [temporaryDirectory URLByAppendingPathComponent:sourceURL.lastPathComponent];
    BOOL copiedModel =
        [fileManager copyItemAtURL:sourceURL toURL:temporaryModel error:&copyError];
    if (!copiedModel) {
        [fileManager removeItemAtURL:temporaryDirectory error:nil];
        if (scoped) [sourceURL stopAccessingSecurityScopedResource];
        if (error) *error = copyError ?: [NSError errorWithDomain:@"com.beruxboss.voicetone.models"
                                                             code:-25
                                                         userInfo:@{NSLocalizedDescriptionKey:@"The model copy failed."}];
        return NO;
    }

    NSURL *sourceDirectory = sourceURL.URLByDeletingLastPathComponent;
    NSArray<NSURL *> *sourceDependencies =
        [self dependencyURLsForDirectory:sourceDirectory.path];
    NSMutableArray<NSURL *> *temporaryDependencies = [NSMutableArray array];
    for (NSURL *sourceDependency in sourceDependencies ?: @[]) {
        NSString *name = sourceDependency.lastPathComponent.lowercaseString;
        BOOL relevant =
            [name hasSuffix:@".index"] ||
            [name containsString:@"hubert"] ||
            [name containsString:@"contentvec"] ||
            [name containsString:@"rmvpe"] ||
            [name containsString:@"astraf0"] ||
            [name hasSuffix:@".pt"];
        if (!relevant) continue;
        NSURL *temporaryDependency =
            [temporaryDirectory URLByAppendingPathComponent:sourceDependency.lastPathComponent];
        if ([fileManager fileExistsAtPath:temporaryDependency.path]) continue;
        if (![fileManager copyItemAtURL:sourceDependency
                                  toURL:temporaryDependency
                                  error:&copyError]) {
            [fileManager removeItemAtURL:temporaryDirectory error:nil];
            if (scoped) [sourceURL stopAccessingSecurityScopedResource];
            if (error) *error = copyError ?: [NSError errorWithDomain:@"com.beruxboss.voicetone.models"
                                                                 code:-26
                                                             userInfo:@{NSLocalizedDescriptionKey:@"A model dependency copy failed."}];
            return NO;
        }
        [temporaryDependencies addObject:temporaryDependency];
    }

    VCAModelMetadata *metadata =
        [self probeModelAtPath:temporaryModel.path error:&copyError];
    if (!metadata) {
        [fileManager removeItemAtURL:temporaryDirectory error:nil];
        if (scoped) [sourceURL stopAccessingSecurityScopedResource];
        if (error) *error = copyError ?: [NSError errorWithDomain:@"com.beruxboss.voicetone.models"
                                                             code:-27
                                                         userInfo:@{NSLocalizedDescriptionKey:@"The copied model failed native probing."}];
        return NO;
    }

    NSError *dependencyError = nil;
    NSString *hubert = [self findHubertForModelAtPath:temporaryModel.path error:&dependencyError];
    if (!hubert) {
        [fileManager removeItemAtURL:temporaryDirectory error:nil];
        if (scoped) [sourceURL stopAccessingSecurityScopedResource];
        if (error) *error = dependencyError ?: [NSError errorWithDomain:@"com.beruxboss.voicetone.models"
                                                                  code:-28
                                                              userInfo:@{NSLocalizedDescriptionKey:@"A matching HuBERT/ContentVec dependency is missing."}];
        return NO;
    }
    NSString *f0Dependency = [self findF0DependencyForModelAtPath:temporaryModel.path error:&dependencyError];
    rvcn_model_info probe;
    memset(&probe, 0, sizeof probe);
    if (rvcn_probe_model(temporaryModel.path.fileSystemRepresentation, &probe) == RVCN_OK &&
        probe.has_f0 && !f0Dependency) {
        [fileManager removeItemAtURL:temporaryDirectory error:nil];
        if (scoped) [sourceURL stopAccessingSecurityScopedResource];
        if (error) *error = dependencyError ?: [NSError errorWithDomain:@"com.beruxboss.voicetone.models"
                                                                  code:-29
                                                              userInfo:@{NSLocalizedDescriptionKey:@"This F0 model requires RMVPE or AstraF0."}];
        return NO;
    }

    NSString *indexPath = [self findIndexForModelAtPath:temporaryModel.path];
    if (indexPath) {
        rvcn_index_info indexProbe;
        memset(&indexProbe, 0, sizeof indexProbe);
        if (rvcn_probe_index(indexPath.fileSystemRepresentation, &indexProbe) != RVCN_OK) {
            [fileManager removeItemAtURL:temporaryDirectory error:nil];
            if (scoped) [sourceURL stopAccessingSecurityScopedResource];
            if (error) *error = [NSError errorWithDomain:@"com.beruxboss.voicetone.models"
                                                    code:-30
                                                userInfo:@{NSLocalizedDescriptionKey:@"The imported index file is invalid."}];
            return NO;
        }
    }

    BOOL movedModel = [fileManager moveItemAtURL:temporaryModel toURL:destination error:&copyError];
    if (!movedModel) {
        [fileManager removeItemAtURL:temporaryDirectory error:nil];
        if (scoped) [sourceURL stopAccessingSecurityScopedResource];
        if (error) *error = copyError ?: [NSError errorWithDomain:@"com.beruxboss.voicetone.models"
                                                             code:-31
                                                         userInfo:@{NSLocalizedDescriptionKey:@"The model could not be committed into Models."}];
        return NO;
    }

    NSMutableArray<NSURL *> *committedDependencies = [NSMutableArray array];
    for (NSURL *temporaryDependency in temporaryDependencies) {
        NSURL *finalDependency =
            [models URLByAppendingPathComponent:temporaryDependency.lastPathComponent];
        if ([fileManager fileExistsAtPath:finalDependency.path]) continue;
        NSError *dependencyCopyError = nil;
        if (![fileManager moveItemAtURL:temporaryDependency
                                  toURL:finalDependency
                                  error:&dependencyCopyError]) {
            [fileManager removeItemAtURL:destination error:nil];
            for (NSURL *committed in committedDependencies) {
                [fileManager removeItemAtURL:committed error:nil];
            }
            [fileManager removeItemAtURL:temporaryDirectory error:nil];
            if (scoped) [sourceURL stopAccessingSecurityScopedResource];
            if (error) *error = dependencyCopyError ?: [NSError errorWithDomain:@"com.beruxboss.voicetone.models"
                                                                           code:-32
                                                                       userInfo:@{NSLocalizedDescriptionKey:
                                                                                      @"A dependency could not be committed atomically."}];
            return NO;
        }
        [committedDependencies addObject:finalDependency];
    }

    [fileManager removeItemAtURL:temporaryDirectory error:nil];
    if (scoped) [sourceURL stopAccessingSecurityScopedResource];
    if (error) *error = nil;
    return YES;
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
    NSString *hubert = [self findHubertForModelAtPath:modelPath error:nil];
    NSString *f0 = [self findF0DependencyForModelAtPath:modelPath error:nil];
    NSString *index = [self findIndexForModelAtPath:modelPath];
    if (hubert) [dependencies addObject:hubert];
    if (f0) [dependencies addObject:f0];
    if (index) [dependencies addObject:index];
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

    NSError *nativeError = nil;
    NSString *hubertPath =
        [self findHubertForModelAtPath:modelPath error:&nativeError];
    if (!hubertPath) {
        self.state = VCAModelStateModelInvalid;
        if (error) *error = nativeError ?: [NSError errorWithDomain:@"com.beruxboss.voicetone.models"
                                                               code:-3
                                                           userInfo:@{NSLocalizedDescriptionKey:
                                                                          @"HuBERT/ContentVec dependency is missing."}];
        self.lastError = error ? *error : nativeError;
        return nil;
    }
    NSString *rmvpePath =
        [self findF0DependencyForModelAtPath:modelPath error:&nativeError];
    rvcn_model_info probe;
    memset(&probe, 0, sizeof probe);
    if (rvcn_probe_model(modelPath.fileSystemRepresentation, &probe) == RVCN_OK &&
        probe.has_f0 && rmvpePath.length == 0) {
        self.state = VCAModelStateModelInvalid;
        if (error) *error = nativeError ?: [NSError errorWithDomain:@"com.beruxboss.voicetone.models"
                                                               code:-3
                                                           userInfo:@{NSLocalizedDescriptionKey:
                                                                          @"RMVPE/AstraF0 dependency is missing."}];
        self.lastError = error ? *error : nativeError;
        return nil;
    }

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
