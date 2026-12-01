#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface EWFCustomTabBarView : UIView

@property (nonatomic, assign) NSUInteger selectedIndex;
@property (nonatomic, weak, nullable) UIView *glassBackdropSource;
@property (nonatomic, copy, nullable) void (^onSelectTab)(NSUInteger index);

- (void)applyCurrentThemeAnimated:(BOOL)animated;
- (void)invalidateGlassBackdrop;

@end

@interface EWFMaterialHeaderView : UIView

@property (nonatomic, copy, nullable) void (^onToggleServer)(void);
- (void)refreshThemeAndStatus;

@end

@interface EWFGlassScrollEdgeView : UIView
- (void)applyCurrentTheme;
@end

NS_ASSUME_NONNULL_END
