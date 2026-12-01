#import "EWFAppDelegate.h"
#import "EWFViewControllers.h"
#import "EWFI18n.h"
#import "EWFFileOps.h"
#import "EWFHttpServer.h"
#import "EWFThemeEngine.h"
#import "EWFLiveStatusManager.h"
#import "EWFCustomNavChrome.h"

@interface EWFAppDelegate () <UITabBarControllerDelegate>
@property (nonatomic, strong) UITabBarController *tabController;
@property (nonatomic, strong) EWFFilesViewController *filesVC;
@property (nonatomic, strong) EWFCustomTabBarView *customTabBar;
@property (nonatomic, strong) UIView *dockedSafeAreaFill;
@property (nonatomic, strong) EWFGlassScrollEdgeView *topScrollEdge;
@property (nonatomic, strong) EWFLiveActivityPillView *livePill;
@end

@implementation EWFAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    [EWFFileOps ensureDocumentsReady];
    [[EWFLiveStatusManager shared] setup];
    [[EWFHttpServer shared] startOnPreferredPort:80];
    [[EWFLiveStatusManager shared] requestNotificationPermissionIfNeeded];

    EWFServerViewController *srv = [EWFServerViewController new];
    self.filesVC = [EWFFilesViewController new];
    EWFStorageViewController *stor = [EWFStorageViewController new];
    EWFSettingsViewController *set = [EWFSettingsViewController new];

    UINavigationController *n1 = [[UINavigationController alloc] initWithRootViewController:srv];
    UINavigationController *n2 = [[UINavigationController alloc] initWithRootViewController:self.filesVC];
    UINavigationController *n3 = [[UINavigationController alloc] initWithRootViewController:stor];
    UINavigationController *n4 = [[UINavigationController alloc] initWithRootViewController:set];

    n1.tabBarItem = [[UITabBarItem alloc] initWithTitle:[EWFI18n tr:@"tab_server"] image:[UIImage systemImageNamed:@"wifi"] tag:0];
    n2.tabBarItem = [[UITabBarItem alloc] initWithTitle:[EWFI18n tr:@"tab_files"] image:[UIImage systemImageNamed:@"folder"] tag:1];
    n3.tabBarItem = [[UITabBarItem alloc] initWithTitle:[EWFI18n tr:@"tab_storage"] image:[UIImage systemImageNamed:@"chart.pie"] tag:2];
    n4.tabBarItem = [[UITabBarItem alloc] initWithTitle:[EWFI18n tr:@"tab_settings"] image:[UIImage systemImageNamed:@"gearshape"] tag:3];

    self.tabController = [UITabBarController new];
    self.tabController.viewControllers = @[n1, n2, n3, n4];
    self.tabController.delegate = self;

    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    self.window.rootViewController = self.tabController;
    [self.window makeKeyAndVisible];

    // 1. Apple HIG Scroll Edge Effect (borde superior suave bajo Liquid Glass)
    self.topScrollEdge = [EWFGlassScrollEdgeView new];
    self.topScrollEdge.translatesAutoresizingMaskIntoConstraints = NO;
    [self.window addSubview:self.topScrollEdge];

    // 2. Relleno para home indicator en Material You docked
    self.dockedSafeAreaFill = [UIView new];
    self.dockedSafeAreaFill.translatesAutoresizingMaskIntoConstraints = NO;
    [self.window addSubview:self.dockedSafeAreaFill];

    // 3. Barra de navegacion inferior personalizada (Liquid Glass HIG / Material 3 Expressive Floating / Material You Docked)
    self.customTabBar = [EWFCustomTabBarView new];
    self.customTabBar.glassBackdropSource = self.tabController.view;
    __weak typeof(self) ws = self;
    self.customTabBar.onSelectTab = ^(NSUInteger idx) {
        ws.tabController.selectedIndex = idx;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(40 * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{
            [ws.customTabBar invalidateGlassBackdrop];
        });
    };
    [self.window addSubview:self.customTabBar];

    // 4. Pildora Live Activity flotante sobre la barra inferior (sin solapar barras superiores)
    self.livePill = [EWFLiveActivityPillView new];
    self.livePill.glassBackdropSource = self.tabController.view;
    [self.window addSubview:self.livePill];

    [NSLayoutConstraint activateConstraints:@[
        [self.topScrollEdge.topAnchor constraintEqualToAnchor:self.window.topAnchor],
        [self.topScrollEdge.leadingAnchor constraintEqualToAnchor:self.window.leadingAnchor],
        [self.topScrollEdge.trailingAnchor constraintEqualToAnchor:self.window.trailingAnchor],
        [self.topScrollEdge.heightAnchor constraintEqualToConstant:88],

        [self.dockedSafeAreaFill.topAnchor constraintEqualToAnchor:self.window.safeAreaLayoutGuide.bottomAnchor],
        [self.dockedSafeAreaFill.leadingAnchor constraintEqualToAnchor:self.window.leadingAnchor],
        [self.dockedSafeAreaFill.trailingAnchor constraintEqualToAnchor:self.window.trailingAnchor],
        [self.dockedSafeAreaFill.bottomAnchor constraintEqualToAnchor:self.window.bottomAnchor],

        [self.customTabBar.leadingAnchor constraintEqualToAnchor:self.window.leadingAnchor],
        [self.customTabBar.trailingAnchor constraintEqualToAnchor:self.window.trailingAnchor],
        [self.customTabBar.bottomAnchor constraintEqualToAnchor:self.window.safeAreaLayoutGuide.bottomAnchor],
        [self.customTabBar.heightAnchor constraintEqualToConstant:68],

        [self.livePill.centerXAnchor constraintEqualToAnchor:self.window.centerXAnchor],
        [self.livePill.bottomAnchor constraintEqualToAnchor:self.window.safeAreaLayoutGuide.bottomAnchor constant:-74]
    ]];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyThemeToChrome) name:EWFThemeDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(handleQuickNav:) name:EWFQuickNavigateNotification object:nil];
    [self applyThemeToChrome];

    UIApplicationShortcutItem *launchShortcut = launchOptions[UIApplicationLaunchOptionsShortcutItemKey];
    if (launchShortcut) {
        [[EWFLiveStatusManager shared] handleShortcutItem:launchShortcut];
    }
    return YES;
}

- (void)applyThemeToChrome {
    EWFThemeEngine *t = [EWFThemeEngine shared];
    [t applyWindowAppearance:self.window];
    [t applyTabBarAppearance:self.tabController.tabBar];

    BOOL customBar = [t usesCustomBottomBar];
    BOOL floating = [t usesFloatingBottomBar];
    CGFloat bottomInset = customBar ? (floating ? 80.0 : 68.0) : 0.0;

    self.dockedSafeAreaFill.hidden = !(customBar && !floating);
    self.dockedSafeAreaFill.backgroundColor = [t surfaceContainerColor];

    for (UIViewController *vc in self.tabController.viewControllers) {
        if ([vc isKindOfClass:[UINavigationController class]]) {
            UINavigationController *nav = (UINavigationController *)vc;
            [t applyNavigationBarAppearance:nav.navigationBar];
            nav.additionalSafeAreaInsets = UIEdgeInsetsMake(0, 0, bottomInset, 0);
        }
    }

    [self.topScrollEdge applyCurrentTheme];
    [self.customTabBar applyCurrentThemeAnimated:NO];
    self.customTabBar.selectedIndex = self.tabController.selectedIndex;
    [self.livePill refreshFromStats];
}

- (void)tabBarController:(UITabBarController *)tabBarController didSelectViewController:(UIViewController *)viewController {
    self.customTabBar.selectedIndex = tabBarController.selectedIndex;
    [self.customTabBar invalidateGlassBackdrop];
}

- (void)handleQuickNav:(NSNotification *)note {
    NSNumber *tab = note.userInfo[@"tab"];
    NSString *mode = note.userInfo[@"mode"];
    if (tab) {
        self.tabController.selectedIndex = tab.unsignedIntegerValue;
        self.customTabBar.selectedIndex = tab.unsignedIntegerValue;
    }
    if ([mode isEqualToString:@"photos"]) {
        [self.filesVC switchToVolume:YES];
    } else if ([mode isEqualToString:@"docs"]) {
        [self.filesVC switchToVolume:NO];
    }
}

- (void)application:(UIApplication *)application performActionForShortcutItem:(UIApplicationShortcutItem *)shortcutItem completionHandler:(void (^)(BOOL))completionHandler {
    BOOL handled = [[EWFLiveStatusManager shared] handleShortcutItem:shortcutItem];
    if (completionHandler) completionHandler(handled);
}

- (void)applicationDidEnterBackground:(UIApplication *)application {
    [[EWFLiveStatusManager shared] applicationDidEnterBackground];
}

- (void)applicationWillEnterForeground:(UIApplication *)application {
    [[EWFLiveStatusManager shared] applicationWillEnterForeground];
}

- (void)applicationDidBecomeActive:(UIApplication *)application {
    if (![EWFHttpServer shared].isRunning) {
        [[EWFHttpServer shared] startOnPreferredPort:80];
    }
    [[EWFLiveStatusManager shared] syncLiveOutputs];
}

@end
