#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface EWFLocalDns : NSObject

+ (instancetype)shared;
+ (NSString *)localWiFiIPv4;

- (void)startWithPort:(uint16_t)port;
- (void)stop;

@property (nonatomic, copy, readonly) NSString *resolvedHostname;

@end

NS_ASSUME_NONNULL_END
