#import <Foundation/Foundation.h>

static NSArray<NSURL *> *VCAMatchingModelDependencies(NSArray<NSURL *> *urls,
                                                       NSArray<NSString *> *needles) {
    NSMutableArray<NSURL *> *matches = [NSMutableArray array];
    for (NSURL *url in urls) {
        NSString *name = url.lastPathComponent.lowercaseString;
        for (NSString *needle in needles) {
            if ([name containsString:needle]) {
                [matches addObject:url];
                break;
            }
        }
    }
    return matches;
}

static NSString *VCASelectUniqueModelDependency(NSArray<NSURL *> *matches,
                                                 NSError **error,
                                                 NSInteger missingCode,
                                                 NSInteger ambiguousCode,
                                                 NSString *missingMessage,
                                                 NSString *ambiguousMessage) {
    if (matches.count == 1) return matches.firstObject.path;
    if (error) {
        NSInteger code = matches.count == 0 ? missingCode : ambiguousCode;
        NSString *message = matches.count == 0 ? missingMessage : ambiguousMessage;
        *error = [NSError errorWithDomain:@"com.beruxboss.voicetone.models"
                                     code:code
                                 userInfo:@{NSLocalizedDescriptionKey: message}];
    }
    return nil;
}

static NSString *VCASelectF0Dependency(NSArray<NSURL *> *rmvpe,
                                       NSArray<NSURL *> *astraf0,
                                       NSError **error) {
    NSMutableArray<NSURL *> *matches = [NSMutableArray arrayWithArray:rmvpe];
    [matches addObjectsFromArray:astraf0];
    return VCASelectUniqueModelDependency(
        matches, error, -14, -15,
        @"This F0 model requires RMVPE or AstraF0.",
        @"Multiple RMVPE/AstraF0 dependencies were found; the model is ambiguous.");
}

static NSString *VCASelectIndexPath(NSString *modelPath,
                                    NSArray<NSURL *> *validIndexes,
                                    NSError **error) {
    NSString *stem = modelPath.lastPathComponent.stringByDeletingPathExtension.lowercaseString;
    NSArray<NSArray<NSString *> *> *preferenceTiers = @[
        @[[stem stringByAppendingString:@".index"]],
        @[[@"added_" stringByAppendingFormat:@"%@.index", stem]],
        @[[@"index_" stringByAppendingFormat:@"%@.index", stem]]
    ];
    for (NSArray<NSString *> *tier in preferenceTiers) {
        NSMutableArray<NSURL *> *matches = [NSMutableArray array];
        for (NSURL *url in validIndexes) {
            if ([tier containsObject:url.lastPathComponent.lowercaseString]) [matches addObject:url];
        }
        if (matches.count == 1) return matches.firstObject.path;
        if (matches.count > 1) {
            if (error) {
                *error = [NSError errorWithDomain:@"com.beruxboss.voicetone.models"
                                             code:-33
                                         userInfo:@{NSLocalizedDescriptionKey:
                                                        @"Multiple valid indexes match the selected model."}];
            }
            return nil;
        }
    }
    if (validIndexes.count == 1) return validIndexes.firstObject.path;
    if (validIndexes.count > 1 && error) {
        *error = [NSError errorWithDomain:@"com.beruxboss.voicetone.models"
                                     code:-33
                                 userInfo:@{NSLocalizedDescriptionKey:
                                                @"Multiple valid indexes were found; the model index is ambiguous."}];
    }
    return nil;
}
