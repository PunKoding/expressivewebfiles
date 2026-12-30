#import "EWFLiveStatusManager.h"
#import "EWFStats.h"
#import "EWFHttpServer.h"
#import "EWFFileOps.h"
#import "EWFThemeEngine.h"
#import "EWFRaytracedGlassView.h"
#import "EWFI18n.h"
#import <UserNotifications/UserNotifications.h>

NSNotificationName const EWFQuickNavigateNotification = @"EWFQuickNavigateNotification";

static NSString *const kPrefLiveNotif = @"ewf_live_notif_enabled";
static NSString *const kNotifCategory = @"EWF_SERVER_LIVE";
static NSString *const kNotifId = @"ewf_live_status";
static NSString *const kActCopy = @"EWF_ACT_COPY_URL";
static NSString *const kActStop = @"EWF_ACT_STOP_SERVER";
static NSString *const kActPhotos = @"EWF_ACT_OPEN_PHOTOS";

@interface EWFLiveActivityPillView ()
@property (nonatomic, assign) BOOL expanded;
@property (nonatomic, strong) EWFGlassBackgroundView *glassBg;
@property (nonatomic, strong) UIView *dotView;
@property (nonatomic, strong) UILabel *compactLabel;
@property (nonatomic, strong) UILabel *urlLabel;
@property (nonatomic, strong) UILabel *speedLabel;
@property (nonatomic, strong) UIProgressView *progressView;
@property (nonatomic, strong) UIButton *actionBtn;
@property (nonatomic, strong) UIStackView *expandedStack;
@property (nonatomic, copy, nullable) NSString *activeTransferId;
@property (nonatomic, strong) NSLayoutConstraint *widthConstraint;
@property (nonatomic, strong) NSLayoutConstraint *heightConstraint;
@end

@implementation EWFLiveActivityPillView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.clipsToBounds = NO;
        self.layer.cornerCurve = kCACornerCurveCircular;
        self.layer.cornerRadius = 14.0;
        self.translatesAutoresizingMaskIntoConstraints = NO;

        _glassBg = [EWFGlassBackgroundView new];
        _glassBg.glassStyle = EWFGlassStylePanel;
        _glassBg.cornerRadius = 14.0;
        _glassBg.interactive = YES;
        _glassBg.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_glassBg];
        [NSLayoutConstraint activateConstraints:@[
            [_glassBg.topAnchor constraintEqualToAnchor:self.topAnchor],
            [_glassBg.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
            [_glassBg.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
            [_glassBg.bottomAnchor constraintEqualToAnchor:self.bottomAnchor]
        ]];

        UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(toggleExpand)];
        [self addGestureRecognizer:tap];

        _dotView = [UIView new];
        _dotView.layer.cornerRadius = 4.5;
        _dotView.translatesAutoresizingMaskIntoConstraints = NO;

        _compactLabel = [UILabel new];
        _compactLabel.font = [UIFont monospacedDigitSystemFontOfSize:12 weight:UIFontWeightSemibold];
        _compactLabel.textColor = [UIColor whiteColor];

        UIStackView *topRow = [[UIStackView alloc] initWithArrangedSubviews:@[_dotView, _compactLabel]];
        topRow.spacing = 7;
        topRow.alignment = UIStackViewAlignmentCenter;
        topRow.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:topRow];

        _urlLabel = [UILabel new];
        _urlLabel.font = [UIFont monospacedSystemFontOfSize:11 weight:UIFontWeightMedium];
        _urlLabel.textColor = [UIColor colorWithWhite:0.86 alpha:1.0];

        _speedLabel = [UILabel new];
        _speedLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightMedium];
        _speedLabel.textColor = [UIColor colorWithWhite:0.95 alpha:1.0];

        _progressView = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
        _progressView.hidden = YES;

        _actionBtn = [UIButton buttonWithType:UIButtonTypeSystem];
        [_actionBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        _actionBtn.titleLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightBold];
        _actionBtn.layer.cornerRadius = 10;
        [_actionBtn addTarget:self action:@selector(pillActionTapped) forControlEvents:UIControlEventTouchUpInside];

        _expandedStack = [[UIStackView alloc] initWithArrangedSubviews:@[_urlLabel, _speedLabel, _progressView, _actionBtn]];
        _expandedStack.axis = UILayoutConstraintAxisVertical;
        _expandedStack.spacing = 5;
        _expandedStack.hidden = YES;
        _expandedStack.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_expandedStack];

        _widthConstraint = [self.widthAnchor constraintEqualToConstant:172];
        _heightConstraint = [self.heightAnchor constraintEqualToConstant:28];
        [NSLayoutConstraint activateConstraints:@[
            _widthConstraint, _heightConstraint,
            [_dotView.widthAnchor constraintEqualToConstant:8],
            [_dotView.heightAnchor constraintEqualToConstant:8],
            [topRow.topAnchor constraintEqualToAnchor:self.topAnchor constant:6],
            [topRow.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
            [topRow.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.leadingAnchor constant:12],
            [topRow.trailingAnchor constraintLessThanOrEqualToAnchor:self.trailingAnchor constant:-12],
            [_expandedStack.topAnchor constraintEqualToAnchor:topRow.bottomAnchor constant:8],
            [_expandedStack.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:14],
            [_expandedStack.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-14]
        ]];

        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshFromStats) name:EWFStatsDidUpdateNotification object:nil];
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshFromStats) name:EWFThemeDidChangeNotification object:nil];
        [self refreshFromStats];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat h = self.bounds.size.height;
    if (h > 2.0) {
        CGFloat r = _expanded ? MIN(22.0, h * 0.5) : (h * 0.5);
        self.layer.cornerCurve = _expanded ? kCACornerCurveContinuous : kCACornerCurveCircular;
        self.layer.cornerRadius = r;
        _glassBg.cornerRadius = r;
        [_glassBg setNeedsLayout];
    }
}

- (void)toggleExpand {
    _expanded = !_expanded;
    _expandedStack.hidden = !_expanded;
    _widthConstraint.constant = _expanded ? 286.0 : 172.0;
    _heightConstraint.constant = _expanded ? 122.0 : 28.0;
    CGFloat r = _expanded ? 22.0 : 14.0;
    self.layer.cornerCurve = _expanded ? kCACornerCurveContinuous : kCACornerCurveCircular;
    self.layer.cornerRadius = r;
    _glassBg.cornerRadius = r;
    [_glassBg updateAppearance];
    [UIView animateWithDuration:0.32 delay:0 usingSpringWithDamping:0.78 initialSpringVelocity:0.6 options:0 animations:^{
        [self.superview layoutIfNeeded];
    } completion:nil];
}

- (void)refreshFromStats {
    EWFStats *s = [EWFStats shared];
    EWFThemeEngine *t = [EWFThemeEngine shared];
    BOOL on = s.serverRunning;
    BOOL isGlass = [t isLiquidGlass];
    _glassBg.hidden = !isGlass;
    self.clipsToBounds = !isGlass;
    if (isGlass) {
        [_glassBg updateWithCornerRadius:(self.expanded ? 22.0 : 14.0)
                                  isDark:[t isDarkEffectiveForTraitCollection:self.traitCollection]
                                   style:EWFGlassStylePanel
                             interactive:YES];
    }

    if ([t isSkeuomorphicIOS6]) {
        self.backgroundColor = [UIColor colorWithRed:0.12 green:0.13 blue:0.15 alpha:0.96];
        self.layer.borderWidth = 1.0;
        self.layer.borderColor = [UIColor colorWithWhite:0.45 alpha:0.6].CGColor;
        _compactLabel.textColor = [UIColor whiteColor];
        _urlLabel.textColor = [UIColor colorWithWhite:0.86 alpha:1.0];
        _speedLabel.textColor = [UIColor colorWithWhite:0.95 alpha:1.0];
    } else if (isGlass) {
        self.backgroundColor = [UIColor clearColor];
        self.layer.borderWidth = 0;
        _compactLabel.textColor = [t onSurfaceColor];
        _urlLabel.textColor = [t onSurfaceVariantColor];
        _speedLabel.textColor = [t onSurfaceColor];
    } else if ([t isMaterialYouSkin]) {
        self.backgroundColor = [t surfaceContainerHighestColor];
        self.layer.borderWidth = 0.8;
        self.layer.borderColor = [t outlineVariantColor].CGColor;
        _compactLabel.textColor = [t onSurfaceColor];
        _urlLabel.textColor = [t onSurfaceVariantColor];
        _speedLabel.textColor = [t onSurfaceColor];
    } else {
        self.backgroundColor = [UIColor colorWithRed:0.07 green:0.08 blue:0.10 alpha:0.92];
        self.layer.borderWidth = 0.7;
        self.layer.borderColor = [[t accentColor] colorWithAlphaComponent:0.55].CGColor;
        _compactLabel.textColor = [UIColor whiteColor];
        _urlLabel.textColor = [UIColor colorWithWhite:0.86 alpha:1.0];
        _speedLabel.textColor = [UIColor colorWithWhite:0.95 alpha:1.0];
    }

    _dotView.backgroundColor = on ? [UIColor systemGreenColor] : [UIColor systemRedColor];
    NSArray<EWFTransferItem *> *active = [s activeTransfersSnapshot];
    EWFTransferItem *cur = active.firstObject;
    _activeTransferId = cur.transferId;

    if (cur) {
        double pct = cur.totalBytes > 0 ? (double)cur.bytesDone / (double)cur.totalBytes : 0.0;
        _compactLabel.text = [NSString stringWithFormat:@"%@ %.0f%%", [cur.direction isEqualToString:@"upload"] ? @"⬆" : @"⬇", pct * 100.0];
        _progressView.hidden = NO;
        _progressView.progress = (float)pct;
        [_actionBtn setTitle:[EWFI18n tr:@"cancel"] forState:UIControlStateNormal];
        _actionBtn.backgroundColor = [UIColor systemRedColor];
    } else {
        uint64_t totalSpd = s.txBytesPerSec + s.rxBytesPerSec;
        _compactLabel.text = on
            ? (totalSpd > 0 ? [EWFI18n formatSpeed:totalSpd] : [NSString stringWithFormat:@"LAN :%u", s.port])
            : [EWFI18n tr:@"server_stopped"];
        _progressView.hidden = YES;
        [_actionBtn setTitle:[EWFI18n tr:@"copy_url"] forState:UIControlStateNormal];
        _actionBtn.backgroundColor = [t accentColor];
    }

    _urlLabel.text = [NSString stringWithFormat:@"http://%@:%u", s.hostIP, s.port];
    _speedLabel.text = [NSString stringWithFormat:@"⬇ %@  ·  ⬆ %@", [EWFI18n formatSpeed:s.txBytesPerSec], [EWFI18n formatSpeed:s.rxBytesPerSec]];
}

- (void)pillActionTapped {
    if (_activeTransferId.length) {
        [[EWFStats shared] cancelTransfer:_activeTransferId];
    } else {
        EWFStats *s = [EWFStats shared];
        [UIPasteboard generalPasteboard].string = [NSString stringWithFormat:@"http://%@:%u", s.hostIP, s.port];
    }
    [self refreshFromStats];
}

@end

@interface EWFLiveStatusManager () <UNUserNotificationCenterDelegate> {
    UIBackgroundTaskIdentifier _bgTask;
    NSTimeInterval _lastNotifSync;
}
@end

@implementation EWFLiveStatusManager

+ (instancetype)shared {
    static EWFLiveStatusManager *inst = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        inst = [[EWFLiveStatusManager alloc] init];
    });
    return inst;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _bgTask = UIBackgroundTaskInvalid;
        NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
        if ([ud objectForKey:kPrefLiveNotif] == nil) {
            [ud setBool:YES forKey:kPrefLiveNotif];
        }
        _liveNotificationsEnabled = [ud boolForKey:kPrefLiveNotif];
    }
    return self;
}

- (void)setLiveNotificationsEnabled:(BOOL)enabled {
    _liveNotificationsEnabled = enabled;
    [[NSUserDefaults standardUserDefaults] setBool:enabled forKey:kPrefLiveNotif];
    if (!enabled) {
        [[UNUserNotificationCenter currentNotificationCenter] removeDeliveredNotificationsWithIdentifiers:@[kNotifId]];
        [[UNUserNotificationCenter currentNotificationCenter] removePendingNotificationRequestsWithIdentifiers:@[kNotifId]];
    } else {
        [self requestNotificationPermissionIfNeeded];
        [self syncLiveOutputs];
    }
}

- (void)setup {
    UNUserNotificationCenter *uc = [UNUserNotificationCenter currentNotificationCenter];
    uc.delegate = self;

    UNNotificationAction *aCopy = [UNNotificationAction actionWithIdentifier:kActCopy title:[EWFI18n tr:@"copy_url"] options:UNNotificationActionOptionNone];
    UNNotificationAction *aStop = [UNNotificationAction actionWithIdentifier:kActStop title:[EWFI18n tr:@"stop_server"] options:UNNotificationActionOptionDestructive];
    UNNotificationAction *aPhotos = [UNNotificationAction actionWithIdentifier:kActPhotos title:[EWFI18n tr:@"vol_photos"] options:UNNotificationActionOptionForeground];
    UNNotificationCategory *cat = [UNNotificationCategory categoryWithIdentifier:kNotifCategory actions:@[aCopy, aPhotos, aStop] intentIdentifiers:@[] options:UNNotificationCategoryOptionCustomDismissAction];
    [uc setNotificationCategories:[NSSet setWithObject:cat]];

    [self registerHomeQuickActions];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onStatsTick) name:EWFStatsDidUpdateNotification object:nil];
}

- (void)requestNotificationPermissionIfNeeded {
    if (!_liveNotificationsEnabled) return;
    [[UNUserNotificationCenter currentNotificationCenter] requestAuthorizationWithOptions:(UNAuthorizationOptionAlert | UNAuthorizationOptionBadge) completionHandler:^(BOOL granted, NSError * _Nullable error) {
        if (granted) {
            dispatch_async(dispatch_get_main_queue(), ^{ [self syncLiveOutputs]; });
        }
    }];
}

- (void)registerHomeQuickActions {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIApplicationShortcutItem *s0 = [[UIApplicationShortcutItem alloc] initWithType:@"com.fotospixel.ewf.server"
                                                                         localizedTitle:[EWFI18n tr:@"tab_server"]
                                                                      localizedSubtitle:[EWFI18n tr:@"server_running"]
                                                                                   icon:[UIApplicationShortcutIcon iconWithSystemImageName:@"wifi"]
                                                                               userInfo:nil];
        UIApplicationShortcutItem *s1 = [[UIApplicationShortcutItem alloc] initWithType:@"com.fotospixel.ewf.photos"
                                                                         localizedTitle:[EWFI18n tr:@"vol_photos"]
                                                                      localizedSubtitle:nil
                                                                                   icon:[UIApplicationShortcutIcon iconWithSystemImageName:@"photo.on.rectangle"]
                                                                               userInfo:nil];
        UIApplicationShortcutItem *s2 = [[UIApplicationShortcutItem alloc] initWithType:@"com.fotospixel.ewf.docs"
                                                                         localizedTitle:[EWFI18n tr:@"vol_documents"]
                                                                      localizedSubtitle:nil
                                                                                   icon:[UIApplicationShortcutIcon iconWithSystemImageName:@"folder"]
                                                                               userInfo:nil];
        UIApplicationShortcutItem *s3 = [[UIApplicationShortcutItem alloc] initWithType:@"com.fotospixel.ewf.copy"
                                                                         localizedTitle:[EWFI18n tr:@"copy_url"]
                                                                      localizedSubtitle:nil
                                                                                   icon:[UIApplicationShortcutIcon iconWithSystemImageName:@"doc.on.clipboard"]
                                                                               userInfo:nil];
        [UIApplication sharedApplication].shortcutItems = @[s0, s1, s2, s3];
    });
}

- (BOOL)handleShortcutItem:(UIApplicationShortcutItem *)item {
    if ([item.type hasSuffix:@".copy"]) {
        EWFStats *s = [EWFStats shared];
        [UIPasteboard generalPasteboard].string = [NSString stringWithFormat:@"http://%@:%u", s.hostIP, s.port];
        return YES;
    }
    NSNumber *tab = @0;
    NSString *mode = @"";
    if ([item.type hasSuffix:@".photos"]) { tab = @1; mode = @"photos"; }
    else if ([item.type hasSuffix:@".docs"]) { tab = @1; mode = @"docs"; }
    [[NSNotificationCenter defaultCenter] postNotificationName:EWFQuickNavigateNotification object:nil userInfo:@{@"tab": tab, @"mode": mode}];
    return YES;
}

- (void)onStatsTick {
    [self saveWidgetSnapshot];
    NSTimeInterval now = [NSDate timeIntervalSinceReferenceDate];
    if (now - _lastNotifSync >= 4.0) {
        _lastNotifSync = now;
        [self syncLiveOutputs];
    }
}

- (NSDictionary<NSString *, id> *)currentWidgetSnapshot {
    EWFStats *s = [EWFStats shared];
    NSArray *vols = [EWFFileOps volumesInfo];
    uint64_t freeBytes = [vols.firstObject[@"freeBytes"] unsignedLongLongValue];
    uint64_t totalBytes = [vols.firstObject[@"totalBytes"] unsignedLongLongValue];
    EWFTransferItem *act = [s activeTransfersSnapshot].firstObject;

    return @{
        @"running": @(s.serverRunning),
        @"url": [NSString stringWithFormat:@"http://%@:%u", s.hostIP, s.port],
        @"mdns": [NSString stringWithFormat:@"http://%@:%u", s.mdnsHost, s.port],
        @"txRate": [EWFI18n formatSpeed:s.txBytesPerSec],
        @"rxRate": [EWFI18n formatSpeed:s.rxBytesPerSec],
        @"freeText": [EWFI18n formatBytes:freeBytes],
        @"totalText": [EWFI18n formatBytes:totalBytes],
        @"activeName": act ? act.name : @"",
        @"activeProgress": @(act && act.totalBytes > 0 ? (double)act.bytesDone / (double)act.totalBytes : 0.0),
        @"updatedAt": @((int64_t)[[NSDate date] timeIntervalSince1970])
    };
}

- (void)saveWidgetSnapshot {
    NSDictionary *snap = [self currentWidgetSnapshot];
    NSData *d = [NSJSONSerialization dataWithJSONObject:snap options:0 error:nil];
    if (d) {
        [[NSUserDefaults standardUserDefaults] setObject:d forKey:@"ewf_widget_snapshot_json"];
    }
}

- (void)syncLiveOutputs {
    [self saveWidgetSnapshot];
    if (!_liveNotificationsEnabled) return;
    EWFStats *s = [EWFStats shared];
    if (!s.serverRunning) {
        [[UNUserNotificationCenter currentNotificationCenter] removeDeliveredNotificationsWithIdentifiers:@[kNotifId]];
        return;
    }

    UNMutableNotificationContent *c = [UNMutableNotificationContent new];
    c.categoryIdentifier = kNotifCategory;
    NSArray<EWFTransferItem *> *active = [s activeTransfersSnapshot];
    EWFTransferItem *cur = active.firstObject;
    if (cur) {
        double pct = cur.totalBytes > 0 ? ((double)cur.bytesDone / (double)cur.totalBytes) * 100.0 : 0.0;
        c.title = [NSString stringWithFormat:@"%@ (%.0f%%)", cur.name, pct];
        c.body = [NSString stringWithFormat:@"⬇ %@ · ⬆ %@ · http://%@:%u",
                  [EWFI18n formatSpeed:s.txBytesPerSec], [EWFI18n formatSpeed:s.rxBytesPerSec], s.hostIP, s.port];
    } else {
        c.title = [EWFI18n tr:@"server_running"];
        c.body = [NSString stringWithFormat:@"http://%@:%u · http://%@:%u", s.mdnsHost, s.port, s.hostIP, s.port];
    }

    UNNotificationRequest *req = [UNNotificationRequest requestWithIdentifier:kNotifId content:c trigger:nil];
    [[UNUserNotificationCenter currentNotificationCenter] addNotificationRequest:req withCompletionHandler:nil];
}

- (void)applicationDidEnterBackground {
    [self syncLiveOutputs];
    if ([[EWFStats shared] activeTransfersSnapshot].count > 0 && _bgTask == UIBackgroundTaskInvalid) {
        _bgTask = [[UIApplication sharedApplication] beginBackgroundTaskWithName:@"EWFTransferKeepAlive" expirationHandler:^{
            [[UIApplication sharedApplication] endBackgroundTask:self->_bgTask];
            self->_bgTask = UIBackgroundTaskInvalid;
        }];
    }
}

- (void)applicationWillEnterForeground {
    if (_bgTask != UIBackgroundTaskInvalid) {
        [[UIApplication sharedApplication] endBackgroundTask:_bgTask];
        _bgTask = UIBackgroundTaskInvalid;
    }
    [self syncLiveOutputs];
}

- (void)userNotificationCenter:(UNUserNotificationCenter *)center didReceiveNotificationResponse:(UNNotificationResponse *)response withCompletionHandler:(void (^)(void))completionHandler {
    NSString *aid = response.actionIdentifier;
    if ([aid isEqualToString:kActCopy]) {
        EWFStats *s = [EWFStats shared];
        [UIPasteboard generalPasteboard].string = [NSString stringWithFormat:@"http://%@:%u", s.hostIP, s.port];
    } else if ([aid isEqualToString:kActStop]) {
        [[EWFHttpServer shared] stop];
        [self syncLiveOutputs];
    } else if ([aid isEqualToString:kActPhotos]) {
        [[NSNotificationCenter defaultCenter] postNotificationName:EWFQuickNavigateNotification object:nil userInfo:@{@"tab": @1, @"mode": @"photos"}];
    }
    if (completionHandler) completionHandler();
}

- (void)userNotificationCenter:(UNUserNotificationCenter *)center willPresentNotification:(UNNotification *)notification withCompletionHandler:(void (^)(UNNotificationPresentationOptions))completionHandler {
    // No molestar con banner si el usuario ya esta dentro viendo la pildora in-app
    if (completionHandler) completionHandler(UNNotificationPresentationOptionList);
}

@end
