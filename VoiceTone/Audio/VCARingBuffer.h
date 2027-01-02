#import <Foundation/Foundation.h>
#include <stddef.h>
#include <stdint.h>

NS_ASSUME_NONNULL_BEGIN

@interface VCARingBuffer : NSObject
@property (nonatomic, readonly) size_t capacity;
@property (nonatomic, readonly) size_t usableCount;
@property (nonatomic, readonly) uint64_t underrunCount;
@property (nonatomic, readonly) uint64_t overrunCount;

- (nullable instancetype)initWithCapacity:(size_t)capacity NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;
- (size_t)push:(const float *)samples count:(size_t)count;
- (size_t)pop:(float *)samples count:(size_t)count;
- (size_t)copy:(float *)samples count:(size_t)count;
- (void)reset;
- (void)resetCounters;
@end

NS_ASSUME_NONNULL_END
