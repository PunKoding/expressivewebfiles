#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSNotificationName const EWFQuickNavigateNotification;

@interface EWFLiveActivityPillView : UIView
@property (nonatomic, weak, nullable) UIView *glassBackdropSource;
- (void)refreshFromStats;
@end

@interface EWFLiveStatusManager : NSObject

+ (instancetype)shared;

@property (nonatomic, assign) BOOL liveNotificationsEnabled;

- (void)setup;
- (void)requestNotificationPermissionIfNeeded;
- (void)registerHomeQuickActions;
- (BOOL)handleShortcutItem:(UIApplicationShortcutItem *)item;

- (void)applicationDidEnterBackground;
- (void)applicationWillEnterForeground;

- (void)syncLiveOutputs;
- (NSDictionary<NSString *, id> *)currentWidgetSnapshot;

@end

NS_ASSUME_NONNULL_END
