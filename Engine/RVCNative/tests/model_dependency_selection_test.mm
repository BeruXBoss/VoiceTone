#import <Foundation/Foundation.h>
#import "VoiceTone/ModelManager/VCAModelDependencySelection.h"

#include <cstdio>

static bool expect(bool condition, const char *name) {
    std::fprintf(stderr, "%s: %s\n", condition ? "PASS" : "FAIL", name);
    return condition;
}

static NSURL *file(NSString *name) {
    return [NSURL fileURLWithPath:[@"/models" stringByAppendingPathComponent:name]];
}

int main() {
    @autoreleasepool {
        bool passed = true;
        NSError *error = nil;
        NSArray<NSURL *> *hubert = VCAMatchingModelDependencies(
            @[file(@"contentvec.pt"), file(@"other.pt")], @[@"contentvec"]);
        passed &= expect([VCASelectUniqueModelDependency(hubert, &error, -12, -11,
                    @"missing", @"ambiguous") isEqualToString:@"/models/contentvec.pt"],
                         "select exactly one matching HuBERT dependency");

        error = nil;
        NSArray<NSURL *> *multipleHubert = VCAMatchingModelDependencies(
            @[file(@"contentvec-a.pt"), file(@"contentvec-b.pt")], @[@"contentvec"]);
        passed &= expect(VCASelectUniqueModelDependency(multipleHubert, &error, -12, -11,
                    @"missing", @"ambiguous") == nil && error.code == -11,
                         "reject multiple matching HuBERT dependencies");

        error = nil;
        passed &= expect([VCASelectF0Dependency(@[file(@"rmvpe.pt")], @[], &error)
                          isEqualToString:@"/models/rmvpe.pt"],
                         "select a single RMVPE dependency");
        error = nil;
        passed &= expect([VCASelectF0Dependency(@[], @[file(@"astraf0.pt")], &error)
                          isEqualToString:@"/models/astraf0.pt"],
                         "select a single AstraF0 dependency");
        error = nil;
        passed &= expect(VCASelectF0Dependency(@[file(@"rmvpe.pt")],
                                               @[file(@"astraf0.pt")], &error) == nil &&
                         error.code == -15,
                         "reject simultaneous RMVPE and AstraF0 candidates");
        error = nil;
        passed &= expect(VCASelectF0Dependency(@[file(@"rmvpe-a.pt"), file(@"rmvpe-b.pt")],
                                               @[], &error) == nil && error.code == -15,
                         "reject multiple candidates of the same F0 type");

        NSArray<NSURL *> *indexes = @[file(@"model.index"), file(@"other.index")];
        error = nil;
        passed &= expect([VCASelectIndexPath(@"/models/model.pth", indexes, &error)
                          isEqualToString:@"/models/model.index"],
                         "prefer index named for the selected model");
        error = nil;
        passed &= expect(VCASelectIndexPath(@"/models/another.pth", indexes, &error) == nil &&
                         error.code == -33,
                         "reject ambiguous unrelated indexes");
        error = nil;
        passed &= expect([VCASelectIndexPath(@"/models/another.pth", @[file(@"only.index")], &error)
                          isEqualToString:@"/models/only.index"],
                         "select the only valid index candidate");
        error = nil;
        passed &= expect(VCASelectIndexPath(@"/models/model.pth",
                                            @[file(@"model.index"), file(@"model.index")],
                                            &error) == nil && error.code == -33,
                         "reject duplicate preferred index paths");
        return passed ? 0 : 1;
    }
}
