#import "VCAPathHelper.h"

@implementation VCAPathHelper

+ (nullable NSURL *)rootHideDocumentsURL {
    NSFileManager *manager = NSFileManager.defaultManager;
    NSArray<NSURL *> *documents = [manager URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask];
    if (documents.count > 0) return documents.firstObject;

    NSString *home = NSHomeDirectory();
    if (home.length > 0) {
        return [NSURL fileURLWithPath:[home stringByAppendingPathComponent:@"Documents"]];
    }
    return nil;
}

+ (nullable NSURL *)voiceToneDataURL {
    NSFileManager *manager = NSFileManager.defaultManager;
    NSURL *base = [manager URLForDirectory:NSApplicationSupportDirectory
                                  inDomain:NSUserDomainMask
                         appropriateForURL:nil
                                    create:YES
                                     error:nil];
    if (!base) base = [self rootHideDocumentsURL];
    if (!base) return nil;
    return [base URLByAppendingPathComponent:@"com.beruxboss.voicetone"
                                 isDirectory:YES];
}

+ (nullable NSURL *)voiceToneModelsURL {
    NSURL *base = [self voiceToneDataURL];
    return base ? [base URLByAppendingPathComponent:@"Models" isDirectory:YES] : nil;
}

+ (nullable NSURL *)voiceToneMetadataURL {
    NSURL *base = [self voiceToneDataURL];
    return base ? [base URLByAppendingPathComponent:@"Metadata" isDirectory:YES] : nil;
}

+ (BOOL)ensureVoiceToneDirectoriesWithError:(NSError * _Nullable * _Nullable)error {
    NSFileManager *manager = NSFileManager.defaultManager;
    NSURL *data = [self voiceToneDataURL];
    NSURL *models = [self voiceToneModelsURL];
    NSURL *metadata = [self voiceToneMetadataURL];
    if (!data || !models || !metadata) {
        if (error) {
            *error = [NSError errorWithDomain:@"com.beruxboss.voicetone.paths"
                                         code:-1
                                     userInfo:@{NSLocalizedDescriptionKey:@"Unable to resolve VoiceTone data directory."}];
        }
        return NO;
    }
    for (NSURL *directory in @[data, models, metadata]) {
        BOOL isDirectory = NO;
        BOOL exists = [manager fileExistsAtPath:directory.path isDirectory:&isDirectory];
        if (!exists) {
            if (![manager createDirectoryAtURL:directory
                   withIntermediateDirectories:YES
                                    attributes:nil
                                         error:error]) return NO;
        } else if (!isDirectory) {
            if (error) {
                *error = [NSError errorWithDomain:@"com.beruxboss.voicetone.paths"
                                             code:-2
                                         userInfo:@{NSLocalizedDescriptionKey:@"VoiceTone data path is not a directory."}];
            }
            return NO;
        }
    }
    return YES;
}

+ (NSArray<NSURL *> *)candidateRootDirectories {
    NSMutableArray<NSURL *> *roots = [NSMutableArray array];
    NSURL *models = [self voiceToneModelsURL];
    if (models) [roots addObject:models];
    NSURL *documents = [self rootHideDocumentsURL];
    if (documents) [roots addObject:[documents URLByAppendingPathComponent:@"VoiceTone/Models" isDirectory:YES]];
    return roots;
}

@end
