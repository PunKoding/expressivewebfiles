#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface EWFI18n : NSObject

+ (NSString *)currentLanguageCode; // "es", "en", "de", "fr", "ja", "zh"
+ (NSString *)tr:(NSString *)key;
+ (NSString *)tr:(NSString *)key withArgs:(NSArray<NSString *> *)args;
+ (NSString *)formatBytes:(uint64_t)bytes;
+ (NSString *)formatSpeed:(uint64_t)bytesPerSec;

@end

NS_ASSUME_NONNULL_END
