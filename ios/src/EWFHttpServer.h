#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface EWFHttpServer : NSObject

+ (instancetype)shared;

@property (nonatomic, assign, readonly) BOOL isRunning;
@property (nonatomic, assign, readonly) uint16_t boundPort;

- (BOOL)startOnPreferredPort:(uint16_t)port;
- (void)stop;

@end

NS_ASSUME_NONNULL_END
