#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface EWFSunburstView : UIView
@property (nonatomic, copy, nullable) void (^onSelectSegment)(NSDictionary<NSString *, id> *segment);
@property (nonatomic, copy, nullable) void (^onDrillLevelChanged)(void);
@property (nonatomic, copy, nullable) void (^onDrillNode)(NSDictionary<NSString *, id> *_Nullable node);
@property (nonatomic, assign, readonly) BOOL canGoBack;

- (void)updateWithTotal:(uint64_t)total children:(NSArray<NSDictionary<NSString *, id> *> *)children centerTitle:(NSString *)title;
- (void)drillIntoNode:(NSDictionary<NSString *, id> *)node;
- (void)goBack;
@end

NS_ASSUME_NONNULL_END
