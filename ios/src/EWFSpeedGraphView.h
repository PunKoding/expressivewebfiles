#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface EWFSpeedGraphView : UIView
- (void)updateWithRxHistory:(NSArray<NSNumber *> *)rx txHistory:(NSArray<NSNumber *> *)tx;
@end

NS_ASSUME_NONNULL_END
