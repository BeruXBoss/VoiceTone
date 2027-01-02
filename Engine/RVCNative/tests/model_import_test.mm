#import <Foundation/Foundation.h>
#include "VoiceTone/ModelManager/VCAModelManager.h"
#include "VoiceTone/ModelManager/VCAPathHelper.h"

#include <cstdlib>
#include <cstdio>
#include <cstring>
#include <string>
#include <sys/stat.h>
#include <unistd.h>

static bool expect(bool condition, const char *name) {
    std::fprintf(stderr, "%s: %s\n", condition ? "PASS" : "FAIL", name);
    return condition;
}

static bool writeFile(NSURL *url, const char *contents) {
    NSData *data = [NSData dataWithBytes:contents length:strlen(contents)];
    return [data writeToURL:url atomically:YES];
}

static bool scanContainsURL(NSArray<NSString *> *paths, NSURL *expectedURL) {
    NSString *expectedPath = expectedURL.URLByResolvingSymlinksInPath.path;
    for (NSString *path in paths) {
        NSString *resolvedPath = [NSURL fileURLWithPath:path].URLByResolvingSymlinksInPath.path;
        if ([resolvedPath isEqualToString:expectedPath]) return true;
    }
    return false;
}

static bool verifyDependencyCopyFailure(VCAModelManager *manager,
                                        NSURL *testRoot,
                                        NSURL *models,
                                        NSString *modelName,
                                        NSString *dependencyName) {
    NSError *error = nil;
    NSURL *source = [testRoot URLByAppendingPathComponent:modelName.stringByDeletingPathExtension
                                              isDirectory:YES];
    if (![NSFileManager.defaultManager createDirectoryAtURL:source
                                withIntermediateDirectories:YES
                                                 attributes:nil
                                                      error:&error]) return false;
    NSURL *model = [source URLByAppendingPathComponent:modelName];
    NSURL *dependency = [source URLByAppendingPathComponent:dependencyName];
    if (!writeFile(model, "checkpoint fixture") || !writeFile(dependency, "dependency fixture")) return false;
    if (chmod(dependency.path.fileSystemRepresentation, 0000) != 0) return false;
    BOOL imported = [manager importModelAtURL:model error:&error];
    chmod(dependency.path.fileSystemRepresentation, 0600);
    NSString *destination = [models URLByAppendingPathComponent:modelName].path;
    return !imported && [error.domain isEqualToString:NSCocoaErrorDomain] &&
           ![NSFileManager.defaultManager fileExistsAtPath:destination];
}

int main() {
    @autoreleasepool {
        char home[] = "/tmp/voicetone-model-import-XXXXXX";
        if (!mkdtemp(home)) return 1;
        setenv("HOME", home, 1);

        NSError *error = nil;
        if (![VCAPathHelper ensureVoiceToneDirectoriesWithError:&error]) {
            std::fprintf(stderr, "Unable to create test data path: %s\n",
                         error.localizedDescription.UTF8String);
            return 1;
        }
        NSURL *models = [VCAPathHelper voiceToneModelsURL];
        NSURL *source = [NSURL fileURLWithPath:[NSString stringWithFormat:@"%s/source", home]
                                   isDirectory:YES];
        NSURL *nested = [source URLByAppendingPathComponent:@"nested" isDirectory:YES];
        if (![NSFileManager.defaultManager createDirectoryAtURL:source
                                    withIntermediateDirectories:YES
                                                     attributes:nil
                                                          error:&error] ||
            ![NSFileManager.defaultManager createDirectoryAtURL:nested
                                    withIntermediateDirectories:YES
                                                     attributes:nil
                                                          error:&error]) return 1;

        NSURL *oldModel = [models URLByAppendingPathComponent:@"existing.pth"];
        if (!writeFile(oldModel, "preserve existing model")) return 1;
        NSURL *pth = [source URLByAppendingPathComponent:@"bad-model.pth"];
        NSURL *pt = [source URLByAppendingPathComponent:@"bad-model.pt"];
        NSURL *uppercasePt = [nested URLByAppendingPathComponent:@"nested-model.PT"];
        NSURL *invalidExtension = [source URLByAppendingPathComponent:@"not-a-model.bin"];
        NSURL *unreadableModel = [source URLByAppendingPathComponent:@"unreadable-model.pth"];
        NSURL *hubert = [source URLByAppendingPathComponent:@"contentvec.pt"];
        NSURL *rmvpe = [source URLByAppendingPathComponent:@"rmvpe.pt"];
        if (!writeFile(pth, "invalid checkpoint") || !writeFile(pt, "invalid checkpoint") ||
            !writeFile(uppercasePt, "invalid checkpoint") ||
            !writeFile(invalidExtension, "not a model") ||
            !writeFile(unreadableModel, "unreadable model") ||
            !writeFile(hubert, "dependency fixture") || !writeFile(rmvpe, "dependency fixture") ||
            chmod(unreadableModel.path.fileSystemRepresentation, 0000) != 0) return 1;

        VCAModelManager *manager = VCAModelManager.sharedManager;
        NSArray<NSString *> *scanned = [manager scanModelsInDirectory:source];
        chmod(unreadableModel.path.fileSystemRepresentation, 0600);
        bool passed = expect(scanContainsURL(scanned, pth), "scan recognizes .pth models");
        passed &= expect(scanContainsURL(scanned, pt), "scan recognizes .pt models");
        passed &= expect(scanContainsURL(scanned, uppercasePt),
                         "scan recognizes uppercase extensions in nested directories");
        passed &= expect(!scanContainsURL(scanned, invalidExtension),
                         "scan excludes unsupported file extensions");
        passed &= expect(!scanContainsURL(scanned, unreadableModel),
                         "scan excludes unreadable model candidates");
        passed &= expect(!scanContainsURL(scanned, hubert) && !scanContainsURL(scanned, rmvpe),
                         "scan excludes known HuBERT and RMVPE dependencies");

        error = nil;
        BOOL pthImported = [manager importModelAtURL:pth error:&error];
        passed &= expect(!pthImported && error && error.code != -20,
                         ".pth passes extension validation and rejects invalid model data");
        error = nil;
        BOOL ptImported = [manager importModelAtURL:pt error:&error];
        passed &= expect(!ptImported && error && error.code != -20,
                         ".pt passes extension validation and rejects invalid model data");
        passed &= expect(![NSFileManager.defaultManager fileExistsAtPath:
                           [models URLByAppendingPathComponent:pth.lastPathComponent].path] &&
                         ![NSFileManager.defaultManager fileExistsAtPath:
                           [models URLByAppendingPathComponent:pt.lastPathComponent].path],
                         "failed probes leave no partially imported model");

        NSData *preserved = [NSData dataWithContentsOfURL:oldModel];
        passed &= expect([preserved isEqualToData:
                          [NSData dataWithBytes:"preserve existing model"
                                         length:strlen("preserve existing model")]],
                         "existing model remains readable after import failures");
        NSArray<NSString *> *remaining = [NSFileManager.defaultManager
            contentsOfDirectoryAtPath:models.path error:nil];
        passed &= expect(remaining.count == 1 && [remaining containsObject:oldModel.lastPathComponent],
                         "temporary model and dependency files are removed after failure");

        error = nil;
        BOOL duplicateImported = [manager importModelAtURL:oldModel error:&error];
        NSData *afterDuplicate = [NSData dataWithContentsOfURL:oldModel];
        passed &= expect(!duplicateImported && error.code == -23 &&
                         [preserved isEqualToData:afterDuplicate],
                         "duplicate filename does not overwrite existing model");

        passed &= expect(verifyDependencyCopyFailure(manager, source, models,
                         @"hubert-copy-failure.pth", @"contentvec-blocked.pt"),
                         "HuBERT copy failure rolls back its model import");
        passed &= expect(verifyDependencyCopyFailure(manager, source, models,
                         @"rmvpe-copy-failure.pth", @"rmvpe-blocked.pt"),
                         "RMVPE copy failure rolls back its model import");
        passed &= expect(verifyDependencyCopyFailure(manager, source, models,
                         @"astraf0-copy-failure.pth", @"astraf0-blocked.pt"),
                         "AstraF0 copy failure rolls back its model import");
        passed &= expect(verifyDependencyCopyFailure(manager, source, models,
                         @"index-copy-failure.pth", @"blocked.index"),
                         "index copy failure rolls back its model import");
        remaining = [NSFileManager.defaultManager contentsOfDirectoryAtPath:models.path error:nil];
        passed &= expect(remaining.count == 1 && [remaining containsObject:oldModel.lastPathComponent],
                         "dependency failures preserve old model and remove temporary files");
        [NSFileManager.defaultManager removeItemAtPath:[NSString stringWithUTF8String:home]
                                                  error:nil];
        return passed ? 0 : 1;
    }
}
