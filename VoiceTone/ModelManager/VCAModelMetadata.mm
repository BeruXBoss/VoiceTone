#import "VCAModelMetadata.h"

@implementation VCAModelMetadata

+ (instancetype)unknownForModelPath:(NSString *)modelPath {
    VCAModelMetadata *metadata = [VCAModelMetadata new];
    metadata.name = modelPath.lastPathComponent.stringByDeletingPathExtension;
    metadata.modelFileName = modelPath.lastPathComponent;
    metadata.author = @"Unknown";
    metadata.source = @"Unknown";
    metadata.license = @"Unknown";
    metadata.version = @"Unknown";
    metadata.modelType = @"RVC";
    metadata.sampleRate = @"Unknown";
    metadata.dependencies = @[];
    metadata.compatibility = @"Unknown";
    return metadata;
}

+ (nullable instancetype)readFromAdjacentJSONForModelPath:(NSString *)modelPath {
    NSString *jsonPath = [modelPath.stringByDeletingPathExtension stringByAppendingPathExtension:@"json"];
    NSData *data = [NSData dataWithContentsOfFile:jsonPath];
    if (!data) return nil;
    NSError *error = nil;
    NSDictionary *object = [NSJSONSerialization JSONObjectWithData:data options:0 error:&error];
    if (error || ![object isKindOfClass:NSDictionary.class]) return nil;

    VCAModelMetadata *metadata = [VCAModelMetadata unknownForModelPath:modelPath];
    NSString *(^stringValue)(NSString *, NSString *) = ^NSString *(NSString *key, NSString *fallback) {
        id value = object[key];
        return [value isKindOfClass:NSString.class] && [(NSString *)value length] > 0 ? value : fallback;
    };
    metadata.name = stringValue(@"name", metadata.name);
    metadata.modelFileName = stringValue(@"modelFileName", modelPath.lastPathComponent);
    metadata.author = stringValue(@"author", @"Unknown");
    metadata.source = stringValue(@"source", @"Unknown");
    metadata.license = stringValue(@"license", @"Unknown");
    metadata.version = stringValue(@"version", @"Unknown");
    metadata.modelType = stringValue(@"modelType", @"RVC");
    metadata.sampleRate = stringValue(@"sampleRate", @"Unknown");
    metadata.compatibility = stringValue(@"compatibility", @"Unknown");
    id dependencies = object[@"dependencies"];
    if ([dependencies isKindOfClass:NSArray.class]) {
        NSMutableArray *strings = [NSMutableArray array];
        for (id item in dependencies) {
            if ([item isKindOfClass:NSString.class]) [strings addObject:item];
        }
        metadata.dependencies = strings;
    }
    return metadata;
}

- (NSDictionary *)dictionaryRepresentation {
    return @{
        @"name": self.name ?: @"Unknown",
        @"modelFileName": self.modelFileName ?: @"Unknown",
        @"author": self.author ?: @"Unknown",
        @"source": self.source ?: @"Unknown",
        @"license": self.license ?: @"Unknown",
        @"version": self.version ?: @"Unknown",
        @"modelType": self.modelType ?: @"RVC",
        @"sampleRate": self.sampleRate ?: @"Unknown",
        @"dependencies": self.dependencies ?: @[],
        @"compatibility": self.compatibility ?: @"Unknown"
    };
}

- (BOOL)writeAdjacentForModelPath:(NSString *)modelPath error:(NSError * _Nullable * _Nullable)error {
    NSString *jsonPath = [modelPath.stringByDeletingPathExtension stringByAppendingPathExtension:@"json"];
    NSError *serializationError = nil;
    NSData *data = [NSJSONSerialization dataWithJSONObject:self.dictionaryRepresentation
                                                   options:NSJSONWritingPrettyPrinted
                                                     error:&serializationError];
    if (serializationError) {
        if (error) *error = serializationError;
        return NO;
    }
    return [data writeToFile:jsonPath options:NSDataWritingAtomic error:error];
}

@end
