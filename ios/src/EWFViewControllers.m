#import "EWFViewControllers.h"
#import "EWFI18n.h"
#import "EWFStats.h"
#import "EWFHttpServer.h"
#import "EWFLocalDns.h"
#import "EWFFileOps.h"
#import "EWFPhotoBridge.h"
#import "EWFPhotosViewController.h"
#import "EWFZipper.h"
#import "EWFSpeedGraphView.h"
#import "EWFSunburstView.h"
#import "EWFThemeEngine.h"
#import "EWFRaytracedGlassView.h"
#import "EWFLiveStatusManager.h"
#import "EWFCustomNavChrome.h"
#import <CoreImage/CoreImage.h>
#import <AVKit/AVKit.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

#pragma mark - Server ViewController

@interface EWFServerViewController () <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, strong) UIScrollView *scrollView;
@property (nonatomic, strong) EWFMaterialHeaderView *materialHeader;
@property (nonatomic, strong) UIView *heroCard;
@property (nonatomic, strong) UIView *speedCard;
@property (nonatomic, strong) EWFPillButton *wStorageBtn;
@property (nonatomic, strong) EWFPillButton *wPhotosBtn;
@property (nonatomic, strong) EWFPillButton *wDocsBtn;

@property (nonatomic, strong) UILabel *statusBadge;
@property (nonatomic, strong) UILabel *mdnsLabel;
@property (nonatomic, strong) UILabel *ipLabel;
@property (nonatomic, strong) UIImageView *qrView;
@property (nonatomic, strong) EWFPillButton *urlCopyButton;
@property (nonatomic, strong) EWFPillButton *toggleBtn;
@property (nonatomic, strong) UILabel *txLabel;
@property (nonatomic, strong) UILabel *rxLabel;
@property (nonatomic, strong) EWFSpeedGraphView *graphView;
@property (nonatomic, strong) UILabel *trHeader;
@property (nonatomic, strong) UITableView *transfersTable;
@property (nonatomic, copy) NSArray<EWFTransferItem *> *transfers;
@property (nonatomic, copy) NSString *lastQrUrl;
@end

@implementation EWFServerViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = [EWFI18n tr:@"tab_server"];

    _scrollView = [UIScrollView new];
    _scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:_scrollView];

    UIStackView *stack = [UIStackView new];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 12;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [_scrollView addSubview:stack];

    [NSLayoutConstraint activateConstraints:@[
        [_scrollView.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [_scrollView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_scrollView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_scrollView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [stack.topAnchor constraintEqualToAnchor:_scrollView.contentLayoutGuide.topAnchor constant:8],
        [stack.leadingAnchor constraintEqualToAnchor:_scrollView.frameLayoutGuide.leadingAnchor constant:16],
        [stack.trailingAnchor constraintEqualToAnchor:_scrollView.frameLayoutGuide.trailingAnchor constant:-16],
        [stack.bottomAnchor constraintEqualToAnchor:_scrollView.contentLayoutGuide.bottomAnchor constant:-16]
    ]];

    // Cabecera editorial Material You / M3 Expressive (visible solo en temas Material You)
    self.materialHeader = [EWFMaterialHeaderView new];
    __weak typeof(self) ws = self;
    self.materialHeader.onToggleServer = ^{ [ws toggleServer]; };
    [stack addArrangedSubview:self.materialHeader];

    // Hero Card: superficie agrupada limpia (Apple HIG en Liquid Glass / Tonal Container en Material You)
    self.heroCard = [UIView new];
    UIStackView *heroStack = [UIStackView new];
    heroStack.axis = UILayoutConstraintAxisVertical;
    heroStack.alignment = UIStackViewAlignmentCenter;
    heroStack.spacing = 9;
    heroStack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.heroCard addSubview:heroStack];
    [NSLayoutConstraint activateConstraints:@[
        [heroStack.topAnchor constraintEqualToAnchor:self.heroCard.topAnchor constant:14],
        [heroStack.leadingAnchor constraintEqualToAnchor:self.heroCard.leadingAnchor constant:18],
        [heroStack.trailingAnchor constraintEqualToAnchor:self.heroCard.trailingAnchor constant:-18],
        [heroStack.bottomAnchor constraintEqualToAnchor:self.heroCard.bottomAnchor constant:-14]
    ]];

    self.statusBadge = [UILabel new];
    self.qrView = [UIImageView new];
    self.qrView.contentMode = UIViewContentModeScaleAspectFit;
    self.qrView.clipsToBounds = YES;
    self.qrView.backgroundColor = [UIColor whiteColor];
    [NSLayoutConstraint activateConstraints:@[
        [self.qrView.widthAnchor constraintEqualToConstant:144],
        [self.qrView.heightAnchor constraintEqualToConstant:144]
    ]];

    self.mdnsLabel = [UILabel new];
    self.mdnsLabel.font = [UIFont monospacedSystemFontOfSize:14 weight:UIFontWeightSemibold];
    self.mdnsLabel.textAlignment = NSTextAlignmentCenter;

    self.ipLabel = [UILabel new];
    self.ipLabel.font = [UIFont monospacedSystemFontOfSize:13 weight:UIFontWeightRegular];
    self.ipLabel.textAlignment = NSTextAlignmentCenter;

    self.urlCopyButton = [EWFPillButton buttonWithType:UIButtonTypeSystem];
    [self.urlCopyButton setTitle:[EWFI18n tr:@"copy_url"] forState:UIControlStateNormal];
    [self.urlCopyButton.heightAnchor constraintEqualToConstant:38].active = YES;
    [self.urlCopyButton.widthAnchor constraintEqualToConstant:180].active = YES;
    [self.urlCopyButton addTarget:self action:@selector(copyPrimaryUrl) forControlEvents:UIControlEventTouchUpInside];

    self.toggleBtn = [EWFPillButton buttonWithType:UIButtonTypeSystem];
    [self.toggleBtn.heightAnchor constraintEqualToConstant:44].active = YES;
    [self.toggleBtn.widthAnchor constraintEqualToConstant:230].active = YES;
    [self.toggleBtn addTarget:self action:@selector(toggleServer) forControlEvents:UIControlEventTouchUpInside];

    [heroStack addArrangedSubview:self.statusBadge];
    [heroStack addArrangedSubview:self.qrView];
    [heroStack addArrangedSubview:self.mdnsLabel];
    [heroStack addArrangedSubview:self.ipLabel];
    [heroStack addArrangedSubview:self.urlCopyButton];
    [heroStack addArrangedSubview:self.toggleBtn];
    [stack addArrangedSubview:self.heroCard];

    // Controles/Widgets rapidos directamente en la fila de acciones
    UIStackView *wStack = [UIStackView new];
    wStack.distribution = UIStackViewDistributionFillEqually;
    wStack.spacing = 8;
    self.wStorageBtn = [self makeWidgetButton:@"externaldrive.fill" title:@"--"];
    [self.wStorageBtn addTarget:self action:@selector(openStorageWidget) forControlEvents:UIControlEventTouchUpInside];
    self.wPhotosBtn = [self makeWidgetButton:@"photo.on.rectangle.angled" title:[EWFI18n tr:@"vol_photos"]];
    [self.wPhotosBtn addTarget:self action:@selector(openPhotosWidget) forControlEvents:UIControlEventTouchUpInside];
    self.wDocsBtn = [self makeWidgetButton:@"folder.fill" title:[EWFI18n tr:@"vol_documents"]];
    [self.wDocsBtn addTarget:self action:@selector(openDocsWidget) forControlEvents:UIControlEventTouchUpInside];
    [wStack addArrangedSubview:self.wStorageBtn];
    [wStack addArrangedSubview:self.wPhotosBtn];
    [wStack addArrangedSubview:self.wDocsBtn];
    [stack addArrangedSubview:wStack];

    // Speed Card
    self.speedCard = [UIView new];
    UIStackView *scStack = [UIStackView new];
    scStack.axis = UILayoutConstraintAxisVertical;
    scStack.spacing = 10;
    scStack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.speedCard addSubview:scStack];
    [NSLayoutConstraint activateConstraints:@[
        [scStack.topAnchor constraintEqualToAnchor:self.speedCard.topAnchor constant:16],
        [scStack.leadingAnchor constraintEqualToAnchor:self.speedCard.leadingAnchor constant:16],
        [scStack.trailingAnchor constraintEqualToAnchor:self.speedCard.trailingAnchor constant:-16],
        [scStack.bottomAnchor constraintEqualToAnchor:self.speedCard.bottomAnchor constant:-16]
    ]];

    UIStackView *kpiRow = [UIStackView new];
    kpiRow.distribution = UIStackViewDistributionFillEqually;
    kpiRow.spacing = 10;
    self.txLabel = [UILabel new];
    self.rxLabel = [UILabel new];
    [kpiRow addArrangedSubview:self.txLabel];
    [kpiRow addArrangedSubview:self.rxLabel];

    self.graphView = [EWFSpeedGraphView new];
    [self.graphView.heightAnchor constraintEqualToConstant:88].active = YES;

    [scStack addArrangedSubview:kpiRow];
    [scStack addArrangedSubview:self.graphView];
    [stack addArrangedSubview:self.speedCard];

    // Transferencias recientes
    self.trHeader = [UILabel new];
    self.trHeader.text = [EWFI18n tr:@"recent_transfers"];
    [stack addArrangedSubview:self.trHeader];

    self.transfersTable = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleInsetGrouped];
    self.transfersTable.dataSource = self;
    self.transfersTable.delegate = self;
    self.transfersTable.scrollEnabled = NO;
    self.transfersTable.backgroundColor = [UIColor clearColor];
    [self.transfersTable.heightAnchor constraintEqualToConstant:210].active = YES;
    [stack addArrangedSubview:self.transfersTable];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshUI) name:EWFStatsDidUpdateNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:EWFThemeDidChangeNotification object:nil];
    [self applyTheme];
    [self refreshUI];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self.navigationController setNavigationBarHidden:[EWFThemeEngine shared].isMaterialYouSkin animated:animated];
}

- (EWFPillButton *)makeWidgetButton:(NSString *)sym title:(NSString *)title {
    EWFPillButton *b = [EWFPillButton buttonWithType:UIButtonTypeSystem];
    [b setImage:[UIImage systemImageNamed:sym] forState:UIControlStateNormal];
    [b setTitle:[NSString stringWithFormat:@" %@", title] forState:UIControlStateNormal];
    [b setPillHorizontalPadding:5.0];
    b.titleLabel.font = [UIFont systemFontOfSize:11.5 weight:UIFontWeightSemibold];
    b.titleLabel.adjustsFontSizeToFitWidth = YES;
    b.titleLabel.minimumScaleFactor = 0.65;
    b.titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    [b.heightAnchor constraintEqualToConstant:42].active = YES;
    return b;
}

- (void)applyTheme {
    EWFThemeEngine *t = [EWFThemeEngine shared];
    if (self.isViewLoaded && self.navigationController) {
        [self.navigationController setNavigationBarHidden:[t isMaterialYouSkin] animated:NO];
    }
    [t applyBackgroundToView:self.view];
    [t styleCardView:self.heroCard];
    [t styleCardView:self.speedCard];

    // Concentricidad real dentro de heroCard
    self.qrView.layer.cornerRadius = [EWFThemeEngine concentricRadiusForOuter:[t cardCornerRadius] padding:14.0];

    // En Material You se ve la cabecera editorial Android y se oculta navbar
    self.materialHeader.hidden = ![t isMaterialYouSkin];
    [self.materialHeader refreshThemeAndStatus];

    self.statusBadge.font = [t sectionFontOfSize:14];
    self.mdnsLabel.textColor = [t primaryColor];
    self.ipLabel.textColor = [t onSurfaceVariantColor];
    self.trHeader.font = [t sectionFontOfSize:15.5];
    self.trHeader.textColor = [t onSurfaceColor];
    self.txLabel.font = [t sectionFontOfSize:13.5];
    self.txLabel.textColor = [t primaryColor];
    self.rxLabel.font = [t sectionFontOfSize:13.5];
    self.rxLabel.textColor = [UIColor systemOrangeColor];

    [t styleButton:self.urlCopyButton variant:([t isLiquidGlass] ? EWFButtonVariantGlass : EWFButtonVariantTonal)];
    EWFButtonVariant wVar = [t isLiquidGlass] ? EWFButtonVariantGlass : EWFButtonVariantTonal;
    [t styleButton:self.wStorageBtn variant:wVar];
    [t styleButton:self.wPhotosBtn variant:wVar];
    [t styleButton:self.wDocsBtn variant:wVar];
    [self refreshUI];
}

- (UIImage *)qrImageForString:(NSString *)str {
    CIFilter *f = [CIFilter filterWithName:@"CIQRCodeGenerator"];
    [f setValue:[str dataUsingEncoding:NSUTF8StringEncoding] forKey:@"inputMessage"];
    [f setValue:@"M" forKey:@"inputCorrectionLevel"];
    CIImage *ci = f.outputImage;
    if (!ci) return nil;
    CIImage *scaled = [ci imageByApplyingTransform:CGAffineTransformMakeScale(8.0, 8.0)];
    CIContext *ctx = [CIContext contextWithOptions:nil];
    CGImageRef cg = [ctx createCGImage:scaled fromRect:scaled.extent];
    UIImage *img = [UIImage imageWithCGImage:cg];
    CGImageRelease(cg);
    return img;
}

- (void)refreshUI {
    EWFStats *s = [EWFStats shared];
    EWFThemeEngine *t = [EWFThemeEngine shared];
    BOOL on = s.serverRunning;

    [self.materialHeader refreshThemeAndStatus];
    self.statusBadge.text = on ? [NSString stringWithFormat:@"● %@", [EWFI18n tr:@"server_running"]]
                               : [NSString stringWithFormat:@"○ %@", [EWFI18n tr:@"server_stopped"]];
    self.statusBadge.textColor = on ? [t primaryColor] : [UIColor systemRedColor];

    NSString *mdnsUrl = [NSString stringWithFormat:@"http://%@:%u", s.mdnsHost, s.port];
    NSString *ipUrl = [NSString stringWithFormat:@"http://%@:%u", s.hostIP, s.port];
    self.mdnsLabel.text = mdnsUrl;
    self.ipLabel.text = ipUrl;

    if (![self.lastQrUrl isEqualToString:ipUrl]) {
        self.lastQrUrl = ipUrl;
        self.qrView.image = [self qrImageForString:ipUrl];
    }

    [self.toggleBtn setTitle:(on ? [EWFI18n tr:@"stop_server"] : [EWFI18n tr:@"start_server"]) forState:UIControlStateNormal];
    if (on) {
        [t attachSpringPhysicsToControl:self.toggleBtn];
        self.toggleBtn.backgroundColor = [UIColor systemRedColor];
        [self.toggleBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        self.toggleBtn.titleLabel.font = [t sectionFontOfSize:14.5];
        CGFloat r = [t buttonCornerRadius];
        self.toggleBtn.capsuleCorners = (r >= 20.0);
        self.toggleBtn.desiredCornerRadius = r;
        [self.toggleBtn setNeedsLayout];
    } else {
        [t styleButton:self.toggleBtn variant:EWFButtonVariantFilled];
    }

    NSDictionary *snap = [[EWFLiveStatusManager shared] currentWidgetSnapshot];
    [self.wStorageBtn setTitle:[NSString stringWithFormat:@" %@", snap[@"freeText"] ?: @"--"] forState:UIControlStateNormal];

    self.txLabel.text = [NSString stringWithFormat:@"⬇ %@: %@", [EWFI18n tr:@"download_speed"], [EWFI18n formatSpeed:s.txBytesPerSec]];
    self.rxLabel.text = [NSString stringWithFormat:@"⬆ %@: %@", [EWFI18n tr:@"upload_speed"], [EWFI18n formatSpeed:s.rxBytesPerSec]];
    [self.graphView updateWithRxHistory:[s rxHistory] txHistory:[s txHistory]];

    NSMutableArray *all = [NSMutableArray arrayWithArray:[s activeTransfersSnapshot]];
    [all addObjectsFromArray:[s recentTransfersSnapshot]];
    self.transfers = all;
    [self.transfersTable reloadData];
}

- (void)openStorageWidget {
    [[NSNotificationCenter defaultCenter] postNotificationName:EWFQuickNavigateNotification object:nil userInfo:@{@"tab": @2, @"mode": @""}];
}
- (void)openPhotosWidget {
    [[NSNotificationCenter defaultCenter] postNotificationName:EWFQuickNavigateNotification object:nil userInfo:@{@"tab": @1, @"mode": @"photos"}];
}
- (void)openDocsWidget {
    [[NSNotificationCenter defaultCenter] postNotificationName:EWFQuickNavigateNotification object:nil userInfo:@{@"tab": @1, @"mode": @"docs"}];
}

- (void)toggleServer {
    if ([EWFHttpServer shared].isRunning) {
        [[EWFHttpServer shared] stop];
    } else {
        [[EWFHttpServer shared] startOnPreferredPort:80];
    }
    [[EWFLiveStatusManager shared] syncLiveOutputs];
    [self refreshUI];
}

- (void)copyPrimaryUrl {
    EWFStats *s = [EWFStats shared];
    NSString *url = [NSString stringWithFormat:@"http://%@:%u", s.hostIP, s.port];
    [UIPasteboard generalPasteboard].string = url;
    UIAlertController *ac = [UIAlertController alertControllerWithTitle:[EWFI18n tr:@"copied"] message:url preferredStyle:UIAlertControllerStyleAlert];
    [ac addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"ok"] style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:ac animated:YES completion:nil];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return MAX((NSInteger)1, (NSInteger)self.transfers.count); }

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"tr"] ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"tr"];
    EWFThemeEngine *t = [EWFThemeEngine shared];
    UIListContentConfiguration *cfg = [cell defaultContentConfiguration];
    cfg.textProperties.font = [t bodyFontOfSize:14];
    cfg.secondaryTextProperties.font = [t captionFontOfSize:12];
    if (self.transfers.count == 0) {
        cfg.text = [EWFI18n tr:@"no_transfers"];
        cfg.textProperties.color = [t onSurfaceVariantColor];
    } else {
        EWFTransferItem *it = self.transfers[indexPath.row];
        cfg.text = [NSString stringWithFormat:@"%@ %@%@", ([it.direction isEqualToString:@"upload"] ? @"⬆" : @"⬇"), it.name, (it.active ? @" (En curso - pulsa para cancelar)" : @"")];
        cfg.textProperties.color = [t onSurfaceColor];
        cfg.secondaryText = [NSString stringWithFormat:@"%@ / %@", [EWFI18n formatBytes:it.bytesDone], [EWFI18n formatBytes:it.totalBytes]];
        cfg.secondaryTextProperties.color = [t onSurfaceVariantColor];
    }
    cell.contentConfiguration = cfg;
    cell.backgroundColor = [t cardColor];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.row < (NSInteger)self.transfers.count) {
        EWFTransferItem *it = self.transfers[indexPath.row];
        if (it.active) {
            [[EWFStats shared] cancelTransfer:it.transferId];
            [self refreshUI];
        }
    }
}

@end

#pragma mark - Files ViewController (MiXplorer Multi-Tab + Native Photos)

@interface EWFFilesTab : NSObject
@property (nonatomic, copy) NSString *path;
@end
@implementation EWFFilesTab
@end

@interface EWFFilesViewController () <UITableViewDataSource, UITableViewDelegate, UISearchBarDelegate, UIDocumentPickerDelegate>
@property (nonatomic, strong) UISegmentedControl *volumeSeg;
@property (nonatomic, strong) UISearchBar *searchBar;
@property (nonatomic, strong) UIView *docsContainer;
@property (nonatomic, strong) UIView *photosContainer;
@property (nonatomic, strong) EWFPhotosViewController *photosVC;

@property (nonatomic, strong) UIScrollView *tabsScroll;
@property (nonatomic, strong) UIStackView *tabsStack;
@property (nonatomic, strong) UISegmentedControl *sortSeg;
@property (nonatomic, strong) UILabel *pathLabel;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UIView *actionBar;

@property (nonatomic, strong) NSMutableArray<EWFFilesTab *> *docTabs;
@property (nonatomic, assign) NSInteger activeDocTabIndex;
@property (nonatomic, copy) NSArray<NSDictionary *> *entries;
@property (nonatomic, strong) NSMutableSet<NSString *> *selectedPaths;
@property (nonatomic, assign) BOOL multiSelectMode;
@property (nonatomic, copy) NSArray<NSString *> *clipboardPaths;
@property (nonatomic, assign) BOOL clipboardMove;
@end

@implementation EWFFilesViewController

- (NSString *)currentPath {
    if (_activeDocTabIndex >= 0 && _activeDocTabIndex < (NSInteger)_docTabs.count) {
        return _docTabs[(NSUInteger)_activeDocTabIndex].path ?: @"";
    }
    return @"";
}

- (void)setCurrentPath:(NSString *)p {
    if (_activeDocTabIndex >= 0 && _activeDocTabIndex < (NSInteger)_docTabs.count) {
        _docTabs[(NSUInteger)_activeDocTabIndex].path = p ?: @"";
    }
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = [EWFI18n tr:@"tab_files"];
    self.selectedPaths = [NSMutableSet set];

    EWFFilesTab *t0 = [EWFFilesTab new];
    t0.path = @"";
    self.docTabs = [NSMutableArray arrayWithObject:t0];
    self.activeDocTabIndex = 0;

    self.volumeSeg = [[UISegmentedControl alloc] initWithItems:@[[EWFI18n tr:@"vol_documents"], [EWFI18n tr:@"vol_photos"]]];
    self.volumeSeg.selectedSegmentIndex = 0;
    [self.volumeSeg addTarget:self action:@selector(volumeChanged) forControlEvents:UIControlEventValueChanged];
    self.volumeSeg.translatesAutoresizingMaskIntoConstraints = NO;

    self.searchBar = [UISearchBar new];
    self.searchBar.placeholder = [EWFI18n tr:@"search_placeholder"];
    self.searchBar.delegate = self;
    self.searchBar.searchBarStyle = UISearchBarStyleMinimal;
    self.searchBar.translatesAutoresizingMaskIntoConstraints = NO;

    self.docsContainer = [UIView new];
    self.docsContainer.translatesAutoresizingMaskIntoConstraints = NO;

    self.photosContainer = [UIView new];
    self.photosContainer.translatesAutoresizingMaskIntoConstraints = NO;
    self.photosContainer.hidden = YES;

    [self.view addSubview:self.volumeSeg];
    [self.view addSubview:self.searchBar];
    [self.view addSubview:self.docsContainer];
    [self.view addSubview:self.photosContainer];

    self.tabsScroll = [UIScrollView new];
    self.tabsScroll.showsHorizontalScrollIndicator = NO;
    self.tabsScroll.translatesAutoresizingMaskIntoConstraints = NO;
    self.tabsStack = [UIStackView new];
    self.tabsStack.spacing = 6;
    self.tabsStack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.tabsScroll addSubview:self.tabsStack];

    self.sortSeg = [[UISegmentedControl alloc] initWithItems:@[@"Nombre", @"Tamaño", @"Fecha"]];
    self.sortSeg.selectedSegmentIndex = 0;
    [self.sortSeg addTarget:self action:@selector(reloadFiles) forControlEvents:UIControlEventValueChanged];
    self.sortSeg.translatesAutoresizingMaskIntoConstraints = NO;

    self.pathLabel = [UILabel new];
    self.pathLabel.translatesAutoresizingMaskIntoConstraints = NO;

    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.backgroundColor = [UIColor clearColor];
    self.tableView.contentInset = UIEdgeInsetsMake(0, 0, 16, 0);
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;
    UIRefreshControl *rc = [UIRefreshControl new];
    [rc addTarget:self action:@selector(reloadFiles) forControlEvents:UIControlEventValueChanged];
    self.tableView.refreshControl = rc;

    self.actionBar = [UIView new];
    self.actionBar.hidden = YES;
    self.actionBar.translatesAutoresizingMaskIntoConstraints = NO;
    UIStackView *abs = [UIStackView new];
    abs.distribution = UIStackViewDistributionFillEqually;
    abs.translatesAutoresizingMaskIntoConstraints = NO;
    NSArray *titles = @[@"Copiar", @"Mover", @"ZIP", @"Marcar", @"Eliminar"];
    for (NSUInteger i = 0; i < titles.count; i++) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
        [b setTitle:titles[i] forState:UIControlStateNormal];
        [b setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        b.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightBold];
        b.tag = (NSInteger)i;
        [b addTarget:self action:@selector(batchActionTapped:) forControlEvents:UIControlEventTouchUpInside];
        [abs addArrangedSubview:b];
    }
    [self.actionBar addSubview:abs];

    [self.docsContainer addSubview:self.tabsScroll];
    [self.docsContainer addSubview:self.sortSeg];
    [self.docsContainer addSubview:self.pathLabel];
    [self.docsContainer addSubview:self.tableView];
    [self.docsContainer addSubview:self.actionBar];

    self.photosVC = [EWFPhotosViewController new];
    [self addChildViewController:self.photosVC];
    self.photosVC.view.frame = self.photosContainer.bounds;
    self.photosVC.view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.photosContainer addSubview:self.photosVC.view];
    [self.photosVC didMoveToParentViewController:self];

    UILayoutGuide *g = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [self.volumeSeg.topAnchor constraintEqualToAnchor:g.topAnchor constant:6],
        [self.volumeSeg.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [self.volumeSeg.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],

        [self.searchBar.topAnchor constraintEqualToAnchor:self.volumeSeg.bottomAnchor constant:2],
        [self.searchBar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:8],
        [self.searchBar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-8],

        [self.docsContainer.topAnchor constraintEqualToAnchor:self.searchBar.bottomAnchor],
        [self.docsContainer.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.docsContainer.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.docsContainer.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],

        [self.photosContainer.topAnchor constraintEqualToAnchor:self.searchBar.bottomAnchor],
        [self.photosContainer.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.photosContainer.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.photosContainer.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],

        [self.tabsScroll.topAnchor constraintEqualToAnchor:self.docsContainer.topAnchor constant:2],
        [self.tabsScroll.leadingAnchor constraintEqualToAnchor:self.docsContainer.leadingAnchor constant:12],
        [self.tabsScroll.trailingAnchor constraintEqualToAnchor:self.docsContainer.trailingAnchor constant:-12],
        [self.tabsScroll.heightAnchor constraintEqualToConstant:34],
        [self.tabsStack.topAnchor constraintEqualToAnchor:self.tabsScroll.contentLayoutGuide.topAnchor],
        [self.tabsStack.leadingAnchor constraintEqualToAnchor:self.tabsScroll.contentLayoutGuide.leadingAnchor],
        [self.tabsStack.trailingAnchor constraintEqualToAnchor:self.tabsScroll.contentLayoutGuide.trailingAnchor],
        [self.tabsStack.bottomAnchor constraintEqualToAnchor:self.tabsScroll.contentLayoutGuide.bottomAnchor],
        [self.tabsStack.heightAnchor constraintEqualToAnchor:self.tabsScroll.frameLayoutGuide.heightAnchor],

        [self.sortSeg.topAnchor constraintEqualToAnchor:self.tabsScroll.bottomAnchor constant:6],
        [self.sortSeg.leadingAnchor constraintEqualToAnchor:self.docsContainer.leadingAnchor constant:14],
        [self.sortSeg.trailingAnchor constraintEqualToAnchor:self.docsContainer.trailingAnchor constant:-14],

        [self.pathLabel.topAnchor constraintEqualToAnchor:self.sortSeg.bottomAnchor constant:6],
        [self.pathLabel.leadingAnchor constraintEqualToAnchor:self.docsContainer.leadingAnchor constant:16],
        [self.pathLabel.trailingAnchor constraintEqualToAnchor:self.docsContainer.trailingAnchor constant:-16],

        [self.tableView.topAnchor constraintEqualToAnchor:self.pathLabel.bottomAnchor constant:4],
        [self.tableView.leadingAnchor constraintEqualToAnchor:self.docsContainer.leadingAnchor],
        [self.tableView.trailingAnchor constraintEqualToAnchor:self.docsContainer.trailingAnchor],
        [self.tableView.bottomAnchor constraintEqualToAnchor:self.docsContainer.bottomAnchor],

        [self.actionBar.leadingAnchor constraintEqualToAnchor:self.docsContainer.leadingAnchor],
        [self.actionBar.trailingAnchor constraintEqualToAnchor:self.docsContainer.trailingAnchor],
        [self.actionBar.bottomAnchor constraintEqualToAnchor:g.bottomAnchor],
        [self.actionBar.heightAnchor constraintEqualToConstant:48],
        [abs.topAnchor constraintEqualToAnchor:self.actionBar.topAnchor],
        [abs.leadingAnchor constraintEqualToAnchor:self.actionBar.leadingAnchor],
        [abs.trailingAnchor constraintEqualToAnchor:self.actionBar.trailingAnchor],
        [abs.bottomAnchor constraintEqualToAnchor:self.actionBar.bottomAnchor]
    ]];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:EWFThemeDidChangeNotification object:nil];
    [self applyTheme];
    [self updateNavButtons];
    [self reloadFiles];
}

- (void)applyTheme {
    EWFThemeEngine *t = [EWFThemeEngine shared];
    [t applyBackgroundToView:self.view];
    self.pathLabel.font = [t sectionFontOfSize:13];
    self.pathLabel.textColor = [t onSurfaceVariantColor];
    self.actionBar.backgroundColor = [t primaryColor];
    self.view.tintColor = [t primaryColor];
    [self renderTabsBar];
    [self.tableView reloadData];
}

- (void)switchToVolume:(BOOL)photos {
    self.volumeSeg.selectedSegmentIndex = photos ? 1 : 0;
    [self volumeChanged];
}

- (void)volumeChanged {
    BOOL photos = (self.volumeSeg.selectedSegmentIndex == 1);
    self.docsContainer.hidden = photos;
    self.photosContainer.hidden = !photos;
    if (photos) [self.photosVC reloadPhotosData];
    else [self reloadFiles];
    [self updateNavButtons];
}

- (void)renderTabsBar {
    for (UIView *v in self.tabsStack.arrangedSubviews) {
        [self.tabsStack removeArrangedSubview:v];
        [v removeFromSuperview];
    }
    EWFThemeEngine *t = [EWFThemeEngine shared];
    for (NSUInteger i = 0; i < self.docTabs.count; i++) {
        EWFFilesTab *tb = self.docTabs[i];
        BOOL active = ((NSInteger)i == self.activeDocTabIndex);
        EWFPillButton *b = [EWFPillButton buttonWithType:UIButtonTypeSystem];
        NSString *name = tb.path.length ? tb.path.lastPathComponent : [EWFI18n tr:@"vol_documents"];
        if (self.docTabs.count > 1 && active) name = [NSString stringWithFormat:@"%@ ✕", name];
        [b setTitle:name forState:UIControlStateNormal];
        [b setPillHorizontalPadding:12.0];
        [b.heightAnchor constraintEqualToConstant:32].active = YES;
        [t styleButton:b variant:(active ? EWFButtonVariantFilled : EWFButtonVariantTonal)];
        b.titleLabel.font = [t sectionFontOfSize:12];
        b.tag = (NSInteger)i;
        [b addTarget:self action:@selector(tabTapped:) forControlEvents:UIControlEventTouchUpInside];
        [self.tabsStack addArrangedSubview:b];
    }
    EWFPillButton *plus = [EWFPillButton buttonWithType:UIButtonTypeSystem];
    [plus setTitle:@"+ Tab" forState:UIControlStateNormal];
    [plus setPillHorizontalPadding:12.0];
    [plus.heightAnchor constraintEqualToConstant:32].active = YES;
    [t styleButton:plus variant:EWFButtonVariantTonal];
    plus.titleLabel.font = [t sectionFontOfSize:12];
    [plus addTarget:self action:@selector(addDocTab) forControlEvents:UIControlEventTouchUpInside];
    [self.tabsStack addArrangedSubview:plus];
}

- (void)tabTapped:(UIButton *)b {
    NSInteger idx = b.tag;
    if (idx == self.activeDocTabIndex && self.docTabs.count > 1) {
        [self.docTabs removeObjectAtIndex:(NSUInteger)idx];
        self.activeDocTabIndex = MIN(idx, (NSInteger)self.docTabs.count - 1);
    } else {
        self.activeDocTabIndex = idx;
    }
    [self reloadFiles];
}

- (void)addDocTab {
    EWFFilesTab *tb = [EWFFilesTab new];
    tb.path = @"";
    [self.docTabs addObject:tb];
    self.activeDocTabIndex = (NSInteger)self.docTabs.count - 1;
    [self reloadFiles];
}

- (void)updateNavButtons {
    BOOL inPhotos = (self.volumeSeg.selectedSegmentIndex == 1);
    NSMutableArray *left = [NSMutableArray array];
    if (!inPhotos && self.currentPath.length > 0) {
        [left addObject:[[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"chevron.left"]
                                                         style:UIBarButtonItemStylePlain target:self action:@selector(goUp)]];
    }
    if (!inPhotos && self.clipboardPaths.count > 0) {
        [left addObject:[[UIBarButtonItem alloc] initWithTitle:@"Pegar" style:UIBarButtonItemStyleDone target:self action:@selector(pasteClipboard)]];
    }
    self.navigationItem.leftBarButtonItems = left;

    UIBarButtonItem *addBtn = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd target:self action:@selector(showAddMenu)];
    if (inPhotos) {
        self.navigationItem.rightBarButtonItems = @[addBtn];
    } else {
        UIBarButtonItem *selBtn = [[UIBarButtonItem alloc] initWithTitle:(self.multiSelectMode ? [EWFI18n tr:@"done"] : [EWFI18n tr:@"select"])
                                                                   style:UIBarButtonItemStylePlain target:self action:@selector(toggleMultiSelect)];
        self.navigationItem.rightBarButtonItems = @[addBtn, selBtn];
    }
}

- (void)goUp {
    if (self.currentPath.length == 0) return;
    self.currentPath = [self.currentPath stringByDeletingLastPathComponent];
    [self reloadFiles];
}

- (void)reloadFiles {
    [self renderTabsBar];
    self.pathLabel.text = self.currentPath.length
        ? [NSString stringWithFormat:@"Documentos / %@", self.currentPath]
        : @"Documentos (App Archivos)";

    NSInteger sortIdx = self.sortSeg.selectedSegmentIndex;
    NSString *vp = self.currentPath;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSMutableArray *list = [[EWFFileOps listEntriesAtVirtualPath:vp] mutableCopy];
        if (sortIdx == 1) {
            [list sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
                if ([a[@"isDir"] boolValue] != [b[@"isDir"] boolValue]) return [a[@"isDir"] boolValue] ? NSOrderedAscending : NSOrderedDescending;
                return [b[@"size"] compare:a[@"size"]];
            }];
        } else if (sortIdx == 2) {
            [list sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
                if ([a[@"isDir"] boolValue] != [b[@"isDir"] boolValue]) return [a[@"isDir"] boolValue] ? NSOrderedAscending : NSOrderedDescending;
                return [b[@"mtime"] compare:a[@"mtime"]];
            }];
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            self.entries = list;
            [self.tableView reloadData];
            [self.tableView.refreshControl endRefreshing];
            [self updateNavButtons];
        });
    });
}

- (void)toggleMultiSelect {
    self.multiSelectMode = !self.multiSelectMode;
    if (!self.multiSelectMode) [self.selectedPaths removeAllObjects];
    self.actionBar.hidden = !self.multiSelectMode;
    [self updateNavButtons];
    [self.tableView reloadData];
}

- (void)showAddMenu {
    BOOL inPhotos = (self.volumeSeg.selectedSegmentIndex == 1);
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:nil message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    if (!inPhotos) {
        [sheet addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"new_folder"] style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
            [self promptCreateDir:YES];
        }]];
        [sheet addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"new_file"] style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
            [self promptCreateDir:NO];
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"import_files"] style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
        UIDocumentPickerViewController *dp = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypeItem] asCopy:YES];
        dp.allowsMultipleSelection = YES;
        dp.delegate = self;
        [self presentViewController:dp animated:YES completion:nil];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"cancel"] style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.barButtonItem = self.navigationItem.rightBarButtonItems.firstObject;
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)promptCreateDir:(BOOL)isDir {
    UIAlertController *ac = [UIAlertController alertControllerWithTitle:(isDir ? [EWFI18n tr:@"new_folder"] : [EWFI18n tr:@"new_file"]) message:nil preferredStyle:UIAlertControllerStyleAlert];
    [ac addTextFieldWithConfigurationHandler:^(UITextField *tf) { tf.placeholder = isDir ? @"Carpeta" : @"nota.txt"; }];
    [ac addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"cancel"] style:UIAlertActionStyleCancel handler:nil]];
    [ac addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"ok"] style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
        NSString *name = ac.textFields.firstObject.text;
        if (!name.length) return;
        NSString *vp = self.currentPath.length ? [self.currentPath stringByAppendingPathComponent:name] : name;
        if (isDir) [EWFFileOps makeDirectoryAtVirtualPath:vp error:nil];
        else [EWFFileOps touchFileAtVirtualPath:vp error:nil];
        [self reloadFiles];
    }]];
    [self presentViewController:ac animated:YES completion:nil];
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    BOOL toPhotos = (self.volumeSeg.selectedSegmentIndex == 1);
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSFileManager *fm = [NSFileManager defaultManager];
        NSString *destDir = toPhotos ? nil : [EWFFileOps resolveDocumentsPath:self.currentPath];
        for (NSURL *u in urls) {
            if (toPhotos) {
                [[EWFPhotoBridge shared] saveFileToPhotos:u albumVirtualPath:nil error:nil];
            } else if (destDir) {
                NSString *target = [destDir stringByAppendingPathComponent:u.lastPathComponent];
                [fm removeItemAtPath:target error:nil];
                [fm copyItemAtURL:u toURL:[NSURL fileURLWithPath:target] error:nil];
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (toPhotos) [self.photosVC reloadPhotosData];
            else [self reloadFiles];
        });
    });
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar {
    [searchBar resignFirstResponder];
    NSString *q = searchBar.text;
    if (self.volumeSeg.selectedSegmentIndex == 1) {
        [self.photosVC applySearchQuery:q];
        return;
    }
    if (!q.length) { [self reloadFiles]; return; }
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSArray *hits = [EWFFileOps searchQuery:q root:self.currentPath];
        dispatch_async(dispatch_get_main_queue(), ^{
            self.entries = hits;
            [self.tableView reloadData];
        });
    });
}

- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText {
    if (searchText.length == 0) {
        if (self.volumeSeg.selectedSegmentIndex == 1) [self.photosVC applySearchQuery:@""];
        else [self reloadFiles];
    }
}

- (void)batchActionTapped:(UIButton *)sender {
    NSArray<NSString *> *paths = self.selectedPaths.allObjects;
    if (paths.count == 0) return;

    if (sender.tag == 0 || sender.tag == 1) {
        self.clipboardPaths = paths;
        self.clipboardMove = (sender.tag == 1);
        [self toggleMultiSelect];
        [self updateNavButtons];
    } else if (sender.tag == 2) {
        NSString *zipVp = self.currentPath.length ? [self.currentPath stringByAppendingPathComponent:@"Seleccion.zip"] : @"Seleccion.zip";
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            [EWFZipper createZipAtVirtualPath:zipVp fromVirtualPaths:paths error:nil];
            dispatch_async(dispatch_get_main_queue(), ^{
                [self toggleMultiSelect];
                [self reloadFiles];
            });
        });
    } else if (sender.tag == 3) {
        for (NSString *p in paths) {
            if (![[EWFStats shared] isPathMarked:p]) [[EWFStats shared] toggleMarkPath:p];
        }
        [self toggleMultiSelect];
    } else if (sender.tag == 4) {
        UIAlertController *ac = [UIAlertController alertControllerWithTitle:[EWFI18n tr:@"delete"]
                                                                    message:[NSString stringWithFormat:@"¿Eliminar %lu elementos?", (unsigned long)paths.count]
                                                             preferredStyle:UIAlertControllerStyleAlert];
        [ac addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"cancel"] style:UIAlertActionStyleCancel handler:nil]];
        [ac addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"delete"] style:UIAlertActionStyleDestructive handler:^(__unused UIAlertAction *a) {
            dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
                [EWFFileOps deleteVirtualPaths:paths error:nil];
                dispatch_async(dispatch_get_main_queue(), ^{
                    [self toggleMultiSelect];
                    [self reloadFiles];
                });
            });
        }]];
        [self presentViewController:ac animated:YES completion:nil];
    }
}

- (void)pasteClipboard {
    if (!self.clipboardPaths.count) return;
    NSArray *srcs = self.clipboardPaths;
    BOOL mv = self.clipboardMove;
    NSString *dest = self.currentPath;
    self.clipboardPaths = nil;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        [EWFFileOps copyVirtualPaths:srcs toDir:dest move:mv error:nil];
        dispatch_async(dispatch_get_main_queue(), ^{ [self reloadFiles]; });
    });
}

#pragma mark - Table DataSource / Delegate

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return self.entries.count; }

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"file"] ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"file"];
    NSDictionary *it = self.entries[indexPath.row];
    NSString *vp = it[@"path"];
    BOOL isDir = [it[@"isDir"] boolValue];
    NSString *ext = it[@"ext"] ?: @"";
    BOOL isArchive = [@[@"zip", @"tar", @"gz"] containsObject:ext];
    BOOL isMedia = [@[@"jpg", @"jpeg", @"png", @"heic", @"mp4", @"mov", @"m4v", @"mp3", @"m4a", @"wav"] containsObject:ext];
    BOOL selected = self.multiSelectMode && [self.selectedPaths containsObject:vp];

    EWFThemeEngine *t = [EWFThemeEngine shared];
    UIColor *bgCol = nil, *fgCol = nil;
    CGFloat badgeR = 12.0;
    [t badgeBackground:&bgCol foreground:&fgCol radius:&badgeR isDir:isDir isArchive:isArchive isMedia:isMedia selected:selected];

    UIListContentConfiguration *cfg = [cell defaultContentConfiguration];
    cfg.text = it[@"name"];
    cfg.textProperties.font = [t titleFontOfSize:14.5];
    cfg.textProperties.color = [t onSurfaceColor];
    cfg.secondaryText = isDir ? @"Carpeta" : [EWFI18n formatBytes:[it[@"size"] unsignedLongLongValue]];
    cfg.secondaryTextProperties.font = [t captionFontOfSize:12];
    cfg.secondaryTextProperties.color = [t onSurfaceVariantColor];

    NSString *sym = selected ? @"checkmark" : (isDir ? @"folder.fill" : (isArchive ? @"doc.zipper" : (isMedia ? @"play.rectangle.fill" : @"doc.fill")));
    UIImage *badgeImg = [self badgeImageWithSymbol:sym bg:bgCol fg:fgCol radius:badgeR];
    cfg.image = badgeImg;
    cfg.imageProperties.maximumSize = CGSizeMake(40, 40);

    cell.contentConfiguration = cfg;
    cell.backgroundColor = [t isMaterialYouSkin] ? [t surfaceColor] : [t cardColor];
    cell.accessoryType = self.multiSelectMode ? UITableViewCellAccessoryNone : UITableViewCellAccessoryDetailButton;
    return cell;
}

- (UIImage *)badgeImageWithSymbol:(NSString *)sym bg:(UIColor *)bg fg:(UIColor *)fg radius:(CGFloat)r {
    CGSize sz = CGSizeMake(40, 40);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0);
    [bg setFill];
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, sz.width, sz.height) cornerRadius:MIN(20.0, r)] fill];
    UIImageSymbolConfiguration *sc = [UIImageSymbolConfiguration configurationWithPointSize:17 weight:UIImageSymbolWeightSemibold];
    UIImage *ic = [[UIImage systemImageNamed:sym withConfiguration:sc] imageWithTintColor:fg renderingMode:UIImageRenderingModeAlwaysOriginal];
    CGSize isz = ic.size;
    [ic drawInRect:CGRectMake((sz.width - isz.width) / 2.0, (sz.height - isz.height) / 2.0, isz.width, isz.height)];
    UIImage *out = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return out;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSDictionary *it = self.entries[indexPath.row];
    NSString *vp = it[@"path"];

    if (self.multiSelectMode) {
        if ([self.selectedPaths containsObject:vp]) [self.selectedPaths removeObject:vp];
        else [self.selectedPaths addObject:vp];
        [tableView reloadRowsAtIndexPaths:@[indexPath] withRowAnimation:UITableViewRowAnimationNone];
        return;
    }
    if ([it[@"isDir"] boolValue]) {
        self.currentPath = vp;
        [self reloadFiles];
        return;
    }

    NSString *ext = it[@"ext"] ?: @"";
    if ([@[@"jpg", @"jpeg", @"png", @"heic", @"heif", @"gif", @"webp"] containsObject:ext]) {
        UIImage *img = [UIImage imageWithContentsOfFile:[EWFFileOps resolveDocumentsPath:vp]];
        UIViewController *vc = [UIViewController new];
        vc.title = it[@"name"];
        vc.view.backgroundColor = [UIColor blackColor];
        UIImageView *iv = [[UIImageView alloc] initWithImage:img];
        iv.contentMode = UIViewContentModeScaleAspectFit;
        iv.frame = vc.view.bounds;
        iv.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [vc.view addSubview:iv];
        [self.navigationController pushViewController:vc animated:YES];
    } else if ([@[@"mp4", @"mov", @"m4v", @"mp3", @"m4a", @"wav"] containsObject:ext]) {
        NSURL *u = [NSURL fileURLWithPath:[EWFFileOps resolveDocumentsPath:vp] ?: @""];
        AVPlayer *pl = [AVPlayer playerWithURL:u];
        AVPlayerViewController *av = [AVPlayerViewController new];
        av.player = pl;
        [self presentViewController:av animated:YES completion:^{ [pl play]; }];
    } else if ([ext isEqualToString:@"zip"]) {
        [self inspectZip:vp];
    } else if ([@[@"txt", @"md", @"json", @"log", @"csv", @"xml", @"html", @"css", @"js", @"yml"] containsObject:ext]) {
        [self openTextEditor:vp];
    } else {
        [self shareVirtualPath:vp];
    }
}

- (void)inspectZip:(NSString *)vp {
    NSArray *items = [EWFZipper listZipEntriesAtVirtualPath:vp error:nil] ?: @[];
    NSMutableArray *lines = [NSMutableArray array];
    for (NSDictionary *e in items) {
        [lines addObject:[NSString stringWithFormat:@"%@ (%@)", e[@"name"], [EWFI18n formatBytes:[e[@"size"] unsignedLongLongValue]]]];
        if (lines.count >= 40) break;
    }
    UIAlertController *ac = [UIAlertController alertControllerWithTitle:vp.lastPathComponent
                                                                message:(lines.count ? [lines componentsJoinedByString:@"\n"] : @"ZIP vacío")
                                                         preferredStyle:UIAlertControllerStyleAlert];
    [ac addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"extract_here"] style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
        [EWFZipper extractZipAtVirtualPath:vp toVirtualDir:self.currentPath error:nil];
        [self reloadFiles];
    }]];
    [ac addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"ok"] style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:ac animated:YES completion:nil];
}

- (void)tableView:(UITableView *)tableView accessoryButtonTappedForRowWithIndexPath:(NSIndexPath *)indexPath {
    NSDictionary *it = self.entries[indexPath.row];
    NSString *vp = it[@"path"];
    BOOL isDir = [it[@"isDir"] boolValue];
    NSString *ext = it[@"ext"] ?: @"";

    UIAlertController *ac = [UIAlertController alertControllerWithTitle:it[@"name"] message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    if (!isDir) {
        [ac addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"share"] style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
            [self shareVirtualPath:vp];
        }]];
    }
    if ([ext isEqualToString:@"zip"]) {
        [ac addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"extract_here"] style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
            [EWFZipper extractZipAtVirtualPath:vp toVirtualDir:self.currentPath error:nil];
            [self reloadFiles];
        }]];
    }
    [ac addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"properties"] style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
        [self showProperties:vp];
    }]];
    [ac addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"copy"] style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
        self.clipboardPaths = @[vp]; self.clipboardMove = NO; [self updateNavButtons];
    }]];
    [ac addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"rename"] style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
        [self promptRename:vp oldName:it[@"name"]];
    }]];
    BOOL marked = [[EWFStats shared] isPathMarked:vp];
    [ac addAction:[UIAlertAction actionWithTitle:(marked ? [EWFI18n tr:@"marked_delete"] : [EWFI18n tr:@"mark_delete"]) style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
        [[EWFStats shared] toggleMarkPath:vp];
    }]];
    [ac addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"delete"] style:UIAlertActionStyleDestructive handler:^(__unused UIAlertAction *a) {
        [EWFFileOps deleteVirtualPaths:@[vp] error:nil];
        [self reloadFiles];
    }]];
    [ac addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"cancel"] style:UIAlertActionStyleCancel handler:nil]];
    ac.popoverPresentationController.sourceView = self.view;
    [self presentViewController:ac animated:YES completion:nil];
}

- (void)openTextEditor:(NSString *)vp {
    NSString *txt = [EWFFileOps readTextAtVirtualPath:vp error:nil] ?: @"";
    UIViewController *vc = [UIViewController new];
    vc.title = vp.lastPathComponent;
    vc.view.backgroundColor = [UIColor systemBackgroundColor];
    UITextView *tv = [UITextView new];
    tv.text = txt;
    tv.font = [UIFont monospacedSystemFontOfSize:13 weight:UIFontWeightRegular];
    tv.translatesAutoresizingMaskIntoConstraints = NO;
    [vc.view addSubview:tv];
    [NSLayoutConstraint activateConstraints:@[
        [tv.topAnchor constraintEqualToAnchor:vc.view.safeAreaLayoutGuide.topAnchor],
        [tv.leadingAnchor constraintEqualToAnchor:vc.view.leadingAnchor constant:8],
        [tv.trailingAnchor constraintEqualToAnchor:vc.view.trailingAnchor constant:-8],
        [tv.bottomAnchor constraintEqualToAnchor:vc.view.safeAreaLayoutGuide.bottomAnchor]
    ]];
    vc.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemSave target:nil action:nil];
    vc.navigationItem.rightBarButtonItem.primaryAction = [UIAction actionWithTitle:@"Save" image:nil identifier:nil handler:^(__unused UIAction *a) {
        [EWFFileOps writeText:tv.text toVirtualPath:vp error:nil];
        [self.navigationController popViewControllerAnimated:YES];
    }];
    [self.navigationController pushViewController:vc animated:YES];
}

- (void)shareVirtualPath:(NSString *)vp {
    NSURL *url = [NSURL fileURLWithPath:[EWFFileOps resolveDocumentsPath:vp] ?: @""];
    UIActivityViewController *av = [[UIActivityViewController alloc] initWithActivityItems:@[url] applicationActivities:nil];
    av.popoverPresentationController.sourceView = self.view;
    [self presentViewController:av animated:YES completion:nil];
}

- (void)showProperties:(NSString *)vp {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSDictionary *info = [EWFFileOps infoForVirtualPath:vp includeHashes:YES];
        dispatch_async(dispatch_get_main_queue(), ^{
            NSString *msg = [NSString stringWithFormat:@"%@\nTamaño: %@\nMD5: %@\nSHA-256: %@",
                             info[@"path"] ?: vp, [EWFI18n formatBytes:[info[@"size"] unsignedLongLongValue]],
                             info[@"md5"] ?: @"-", info[@"sha256"] ?: @"-"];
            UIAlertController *ac = [UIAlertController alertControllerWithTitle:info[@"name"] message:msg preferredStyle:UIAlertControllerStyleAlert];
            [ac addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"ok"] style:UIAlertActionStyleDefault handler:nil]];
            [self presentViewController:ac animated:YES completion:nil];
        });
    });
}

- (void)promptRename:(NSString *)vp oldName:(NSString *)oldName {
    UIAlertController *ac = [UIAlertController alertControllerWithTitle:[EWFI18n tr:@"rename"] message:nil preferredStyle:UIAlertControllerStyleAlert];
    [ac addTextFieldWithConfigurationHandler:^(UITextField *tf) { tf.text = oldName; }];
    [ac addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"cancel"] style:UIAlertActionStyleCancel handler:nil]];
    [ac addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"ok"] style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
        NSString *n = ac.textFields.firstObject.text;
        if (n.length && ![n isEqualToString:oldName]) {
            [EWFFileOps renameVirtualPath:vp toName:n error:nil];
            [self reloadFiles];
        }
    }]];
    [self presentViewController:ac animated:YES completion:nil];
}

@end

#pragma mark - Storage ViewController (Drill-down + Long-press Basket)

@interface EWFStorageViewController () <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, strong) UISegmentedControl *seg;
@property (nonatomic, strong) UIView *dialHeaderView;
@property (nonatomic, strong) EWFSunburstView *sunburst;
@property (nonatomic, strong) UILabel *summaryLabel;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UIButton *basketBtn;
@property (nonatomic, strong) UIButton *backSunBtn;

@property (nonatomic, strong) UIView *miniBar;
@property (nonatomic, strong) UIImageView *miniIconView;
@property (nonatomic, strong) UILabel *miniSummaryLabel;
@property (nonatomic, strong) UIButton *miniBackBtn;
@property (nonatomic, strong) EWFPillButton *miniBasketBtn;

@property (nonatomic, assign) uint64_t currentTotalBytes;
@property (nonatomic, copy) NSArray<NSDictionary *> *topFiles;
@property (nonatomic, copy) NSArray<NSDictionary *> *rootAlbums;
@property (nonatomic, strong, nullable) NSDictionary *drilledNode;
@property (nonatomic, copy) NSArray<NSDictionary *> *displayedRows;
@end

@implementation EWFStorageViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = [EWFI18n tr:@"tab_storage"];

    self.seg = [[UISegmentedControl alloc] initWithItems:@[[EWFI18n tr:@"vol_documents"], [EWFI18n tr:@"vol_photos"]]];
    self.seg.selectedSegmentIndex = 0;
    [self.seg addTarget:self action:@selector(runAnalyze) forControlEvents:UIControlEventValueChanged];
    self.seg.translatesAutoresizingMaskIntoConstraints = NO;

    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleInsetGrouped];
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.alwaysBounceVertical = YES;
    self.tableView.backgroundColor = [UIColor clearColor];
    self.tableView.contentInset = UIEdgeInsetsMake(0, 0, 16, 0);
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;

    UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(handleLongPress:)];
    [self.tableView addGestureRecognizer:lp];

    // Header del dial dentro del scroll para minimizar suavemente al hacer scroll
    CGFloat initW = (self.view.bounds.size.width > 10) ? self.view.bounds.size.width : 375.0;
    self.dialHeaderView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, initW, 318.0)];
    self.dialHeaderView.clipsToBounds = YES;

    self.summaryLabel = [UILabel new];
    self.summaryLabel.textAlignment = NSTextAlignmentCenter;
    self.summaryLabel.numberOfLines = 2;
    self.summaryLabel.translatesAutoresizingMaskIntoConstraints = NO;

    self.sunburst = [EWFSunburstView new];
    self.sunburst.translatesAutoresizingMaskIntoConstraints = NO;
    __weak typeof(self) ws = self;
    self.sunburst.onSelectSegment = ^(NSDictionary *seg) {
        NSString *msg = [NSString stringWithFormat:@"%@ · %@", seg[@"name"], [EWFI18n formatBytes:[seg[@"size"] unsignedLongLongValue]]];
        UIAlertController *ac = [UIAlertController alertControllerWithTitle:seg[@"name"] message:msg preferredStyle:UIAlertControllerStyleAlert];
        [ac addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"ok"] style:UIAlertActionStyleDefault handler:nil]];
        [ws presentViewController:ac animated:YES completion:nil];
    };
    self.sunburst.onDrillLevelChanged = ^{
        BOOL canBack = ws.sunburst.canGoBack;
        ws.backSunBtn.hidden = !canBack;
        ws.miniBackBtn.hidden = !canBack;
        [ws updateMiniBarSummary];
    };
    self.sunburst.onDrillNode = ^(NSDictionary * _Nullable node) {
        ws.drilledNode = node;
        [ws updateMiniBarSummary];
        [ws refreshDisplayedRows];
    };

    self.backSunBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.backSunBtn setTitle:@"← Volver" forState:UIControlStateNormal];
    self.backSunBtn.hidden = YES;
    self.backSunBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [self.backSunBtn addTarget:self.sunburst action:@selector(goBack) forControlEvents:UIControlEventTouchUpInside];

    self.basketBtn = [EWFPillButton buttonWithType:UIButtonTypeSystem];
    self.basketBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [self.basketBtn addTarget:self action:@selector(openBasket) forControlEvents:UIControlEventTouchUpInside];

    [self.dialHeaderView addSubview:self.summaryLabel];
    [self.dialHeaderView addSubview:self.sunburst];
    [self.dialHeaderView addSubview:self.backSunBtn];
    [self.dialHeaderView addSubview:self.basketBtn];
    [NSLayoutConstraint activateConstraints:@[
        [self.summaryLabel.topAnchor constraintEqualToAnchor:self.dialHeaderView.topAnchor constant:6],
        [self.summaryLabel.leadingAnchor constraintEqualToAnchor:self.dialHeaderView.leadingAnchor constant:16],
        [self.summaryLabel.trailingAnchor constraintEqualToAnchor:self.dialHeaderView.trailingAnchor constant:-16],

        [self.sunburst.topAnchor constraintEqualToAnchor:self.summaryLabel.bottomAnchor constant:4],
        [self.sunburst.centerXAnchor constraintEqualToAnchor:self.dialHeaderView.centerXAnchor],
        [self.sunburst.widthAnchor constraintEqualToConstant:216],
        [self.sunburst.heightAnchor constraintEqualToConstant:216],

        [self.backSunBtn.topAnchor constraintEqualToAnchor:self.sunburst.topAnchor],
        [self.backSunBtn.leadingAnchor constraintEqualToAnchor:self.dialHeaderView.leadingAnchor constant:16],

        [self.basketBtn.topAnchor constraintEqualToAnchor:self.sunburst.bottomAnchor constant:8],
        [self.basketBtn.centerXAnchor constraintEqualToAnchor:self.dialHeaderView.centerXAnchor],
        [self.basketBtn.widthAnchor constraintEqualToConstant:220],
        [self.basketBtn.heightAnchor constraintEqualToConstant:40]
    ]];
    self.tableView.tableHeaderView = self.dialHeaderView;

    // Barra compacta fijada al minimizar el dial durante scroll
    self.miniBar = [UIView new];
    self.miniBar.alpha = 0.0;
    self.miniBar.userInteractionEnabled = NO;
    self.miniBar.layer.cornerCurve = kCACornerCurveCircular;
    self.miniBar.layer.cornerRadius = 20.0;
    self.miniBar.translatesAutoresizingMaskIntoConstraints = NO;

    UIControl *miniTap = [UIControl new];
    miniTap.translatesAutoresizingMaskIntoConstraints = NO;
    [miniTap addTarget:self action:@selector(expandDial) forControlEvents:UIControlEventTouchUpInside];

    UIImageSymbolConfiguration *icfg = [UIImageSymbolConfiguration configurationWithPointSize:15 weight:UIImageSymbolWeightSemibold];
    self.miniIconView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chart.pie.fill" withConfiguration:icfg]];
    self.miniIconView.contentMode = UIViewContentModeScaleAspectFit;
    self.miniIconView.userInteractionEnabled = NO;
    self.miniIconView.translatesAutoresizingMaskIntoConstraints = NO;

    self.miniSummaryLabel = [UILabel new];
    self.miniSummaryLabel.userInteractionEnabled = NO;
    self.miniSummaryLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    self.miniSummaryLabel.translatesAutoresizingMaskIntoConstraints = NO;

    UIStackView *tapStack = [[UIStackView alloc] initWithArrangedSubviews:@[self.miniIconView, self.miniSummaryLabel]];
    tapStack.spacing = 7;
    tapStack.alignment = UIStackViewAlignmentCenter;
    tapStack.userInteractionEnabled = NO;
    tapStack.translatesAutoresizingMaskIntoConstraints = NO;
    [miniTap addSubview:tapStack];

    self.miniBackBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.miniBackBtn setTitle:@"←" forState:UIControlStateNormal];
    self.miniBackBtn.titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightBold];
    self.miniBackBtn.hidden = YES;
    self.miniBackBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [self.miniBackBtn addTarget:self.sunburst action:@selector(goBack) forControlEvents:UIControlEventTouchUpInside];

    self.miniBasketBtn = [EWFPillButton buttonWithType:UIButtonTypeSystem];
    [self.miniBasketBtn setPillHorizontalPadding:10.0];
    self.miniBasketBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [self.miniBasketBtn addTarget:self action:@selector(openBasket) forControlEvents:UIControlEventTouchUpInside];

    UIStackView *miniRow = [[UIStackView alloc] initWithArrangedSubviews:@[miniTap, self.miniBackBtn, self.miniBasketBtn]];
    miniRow.spacing = 8;
    miniRow.alignment = UIStackViewAlignmentCenter;
    miniRow.translatesAutoresizingMaskIntoConstraints = NO;
    [self.miniBar addSubview:miniRow];

    [self.view addSubview:self.seg];
    [self.view addSubview:self.tableView];
    [self.view addSubview:self.miniBar];

    UILayoutGuide *g = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [self.seg.topAnchor constraintEqualToAnchor:g.topAnchor constant:6],
        [self.seg.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [self.seg.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],

        [self.tableView.topAnchor constraintEqualToAnchor:self.seg.bottomAnchor constant:6],
        [self.tableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.tableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.tableView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],

        [self.miniBar.topAnchor constraintEqualToAnchor:self.seg.bottomAnchor constant:4],
        [self.miniBar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:12],
        [self.miniBar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-12],
        [self.miniBar.heightAnchor constraintEqualToConstant:40],

        [self.miniIconView.widthAnchor constraintEqualToConstant:18],
        [self.miniIconView.heightAnchor constraintEqualToConstant:18],
        [tapStack.topAnchor constraintEqualToAnchor:miniTap.topAnchor],
        [tapStack.bottomAnchor constraintEqualToAnchor:miniTap.bottomAnchor],
        [tapStack.leadingAnchor constraintEqualToAnchor:miniTap.leadingAnchor],
        [tapStack.trailingAnchor constraintEqualToAnchor:miniTap.trailingAnchor],
        [self.miniBasketBtn.heightAnchor constraintEqualToConstant:28],

        [miniRow.topAnchor constraintEqualToAnchor:self.miniBar.topAnchor constant:4],
        [miniRow.bottomAnchor constraintEqualToAnchor:self.miniBar.bottomAnchor constant:-4],
        [miniRow.leadingAnchor constraintEqualToAnchor:self.miniBar.leadingAnchor constant:12],
        [miniRow.trailingAnchor constraintEqualToAnchor:self.miniBar.trailingAnchor constant:-8]
    ]];

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(runAnalyze)];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(updateBasketButton) name:EWFStatsDidUpdateNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:EWFThemeDidChangeNotification object:nil];
    [self applyTheme];
    [self updateBasketButton];
    [self runAnalyze];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat tw = self.tableView.bounds.size.width;
    if (tw > 10 && self.dialHeaderView && fabs(self.dialHeaderView.frame.size.width - tw) > 0.5) {
        CGRect f = self.dialHeaderView.frame;
        f.size.width = tw;
        f.size.height = 318.0;
        self.dialHeaderView.frame = f;
        self.tableView.tableHeaderView = self.dialHeaderView;
    }
}

- (void)expandDial {
    [self.tableView setContentOffset:CGPointMake(0, -self.tableView.adjustedContentInset.top) animated:YES];
}

- (void)scrollViewDidScroll:(UIScrollView *)scrollView {
    CGFloat y = scrollView.contentOffset.y + scrollView.adjustedContentInset.top;
    CGFloat p = MIN(1.0, MAX(0.0, y / 220.0));
    CGFloat sc = 1.0 - 0.32 * p;
    self.sunburst.transform = CGAffineTransformMakeScale(sc, sc);
    self.sunburst.alpha = MAX(0.0, 1.0 - p * 1.35);

    CGFloat ma = MIN(1.0, MAX(0.0, (y - 165.0) / 55.0));
    self.miniBar.alpha = ma;
    self.miniBar.userInteractionEnabled = (ma > 0.5);
}

- (void)updateMiniBarSummary {
    NSString *volTitle = (self.seg.selectedSegmentIndex == 1) ? [EWFI18n tr:@"vol_photos"] : [EWFI18n tr:@"vol_documents"];
    NSString *lvlTitle = self.drilledNode[@"name"] ?: volTitle;
    uint64_t bytes = self.drilledNode ? [self.drilledNode[@"size"] unsignedLongLongValue] : self.currentTotalBytes;
    self.miniSummaryLabel.text = [NSString stringWithFormat:@"%@ · %@", lvlTitle, [EWFI18n formatBytes:bytes]];
}

- (void)applyTheme {
    EWFThemeEngine *t = [EWFThemeEngine shared];
    [t applyBackgroundToView:self.view];
    self.summaryLabel.font = [t captionFontOfSize:12.5];
    self.summaryLabel.textColor = [t onSurfaceVariantColor];
    [t styleButton:self.basketBtn variant:EWFButtonVariantFilled];

    self.miniBar.backgroundColor = [t cardColor];
    self.miniBar.layer.borderWidth = 0.8;
    self.miniBar.layer.borderColor = [t outlineVariantColor].CGColor;
    self.miniBar.layer.shadowColor = [UIColor blackColor].CGColor;
    self.miniBar.layer.shadowOpacity = 0.16;
    self.miniBar.layer.shadowOffset = CGSizeMake(0, 4);
    self.miniBar.layer.shadowRadius = 10;
    self.miniIconView.tintColor = [t primaryColor];
    self.miniSummaryLabel.font = [t sectionFontOfSize:13];
    self.miniSummaryLabel.textColor = [t onSurfaceColor];
    self.miniBackBtn.tintColor = [t primaryColor];
    [t styleButton:self.miniBasketBtn variant:EWFButtonVariantTonal];
    self.miniBasketBtn.titleLabel.font = [t sectionFontOfSize:11.5];

    [self.sunburst setNeedsDisplay];
    [self.tableView reloadData];
}

- (void)updateBasketButton {
    NSUInteger c = [EWFStats shared].markedPathsSnapshot.count;
    [self.basketBtn setTitle:[EWFI18n tr:@"view_marked_list" withArgs:@[@(c).stringValue]] forState:UIControlStateNormal];
    [self.miniBasketBtn setTitle:[NSString stringWithFormat:@"Lista (%lu)", (unsigned long)c] forState:UIControlStateNormal];
    [self.tableView reloadData];
}

- (void)refreshDisplayedRows {
    if (self.drilledNode) {
        self.displayedRows = self.drilledNode[@"items"] ?: self.drilledNode[@"children"] ?: @[];
    } else if (self.seg.selectedSegmentIndex == 1) {
        self.displayedRows = self.rootAlbums ?: @[];
    } else {
        self.displayedRows = self.topFiles ?: @[];
    }
    [self.tableView reloadData];
}

- (void)runAnalyze {
    NSString *root = (self.seg.selectedSegmentIndex == 1) ? @"@photos" : @"";
    NSString *title = (self.seg.selectedSegmentIndex == 1) ? [EWFI18n tr:@"vol_photos"] : [EWFI18n tr:@"vol_documents"];

    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSDictionary *res = [EWFFileOps analyzeStorageAtRoot:root];
        NSArray *vols = [EWFFileOps volumesInfo];
        uint64_t freeBytes = [vols.firstObject[@"freeBytes"] unsignedLongLongValue];
        dispatch_async(dispatch_get_main_queue(), ^{
            uint64_t total = [res[@"total"] unsignedLongLongValue];
            self.currentTotalBytes = total;
            self.summaryLabel.text = [NSString stringWithFormat:@"%@: %@ · Libre iPhone: %@\nMantén pulsado un archivo para marcarlo",
                                      title, [EWFI18n formatBytes:total], [EWFI18n formatBytes:freeBytes]];
            self.drilledNode = nil;
            self.rootAlbums = res[@"albums"] ?: @[];
            self.topFiles = res[@"topFiles"] ?: @[];
            [self.sunburst updateWithTotal:total children:res[@"children"] ?: @[] centerTitle:title];
            self.backSunBtn.hidden = YES;
            self.miniBackBtn.hidden = YES;
            [self updateMiniBarSummary];
            [self refreshDisplayedRows];
            [self.tableView setContentOffset:CGPointMake(0, -self.tableView.adjustedContentInset.top) animated:NO];
            [self scrollViewDidScroll:self.tableView];
        });
    });
}

- (void)handleLongPress:(UILongPressGestureRecognizer *)gr {
    if (gr.state != UIGestureRecognizerStateBegan) return;
    CGPoint pt = [gr locationInView:self.tableView];
    NSIndexPath *ip = [self.tableView indexPathForRowAtPoint:pt];
    if (!ip || ip.row >= (NSInteger)self.displayedRows.count) return;
    NSDictionary *row = self.displayedRows[ip.row];
    if ([row[@"isAlbum"] boolValue] || [row[@"children"] count] > 0) return;
    UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
    [haptic impactOccurred];
    [[EWFStats shared] toggleMarkPath:row[@"path"]];
}

- (void)openBasket {
    NSMutableArray<NSString *> *marked = [[EWFStats shared].markedPathsSnapshot mutableCopy];
    UIAlertController *ac = [UIAlertController alertControllerWithTitle:[EWFI18n tr:@"view_marked_list" withArgs:@[@(marked.count).stringValue]]
                                                                message:(marked.count ? @"Pulsa un archivo para retirarlo de la lista:" : @"Sin elementos marcados")
                                                         preferredStyle:UIAlertControllerStyleActionSheet];
    for (NSString *vp in marked) {
        [ac addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"✕ Quitar: %@", vp.lastPathComponent]
                                               style:UIAlertActionStyleDefault
                                             handler:^(__unused UIAlertAction *a) {
            [[EWFStats shared] unmarkPath:vp];
        }]];
        if (ac.actions.count >= 8) break;
    }
    if (marked.count > 0) {
        [ac addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"delete_all_marked" withArgs:@[@(marked.count).stringValue]]
                                               style:UIAlertActionStyleDestructive
                                             handler:^(__unused UIAlertAction *a) {
            dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
                [EWFFileOps deleteVirtualPaths:marked error:nil];
                [[EWFStats shared] clearMarkedPaths];
                dispatch_async(dispatch_get_main_queue(), ^{ [self runAnalyze]; });
            });
        }]];
    }
    [ac addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"cancel"] style:UIAlertActionStyleCancel handler:nil]];
    ac.popoverPresentationController.sourceView = self.basketBtn;
    [self presentViewController:ac animated:YES completion:nil];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return self.displayedRows.count; }

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"top"] ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"top"];
    NSDictionary *f = self.displayedRows[indexPath.row];
    NSString *vp = f[@"path"] ?: @"";
    BOOL isAlbum = [f[@"isAlbum"] boolValue];
    BOOL isContainer = isAlbum || ([f[@"children"] count] > 0);
    BOOL marked = !isContainer && [[EWFStats shared] isPathMarked:vp];
    EWFThemeEngine *t = [EWFThemeEngine shared];

    UIListContentConfiguration *cfg = [cell defaultContentConfiguration];
    cfg.text = f[@"name"];
    cfg.textProperties.font = [t titleFontOfSize:14.5];
    cfg.textProperties.color = [t onSurfaceColor];
    if (isAlbum) {
        cfg.image = [UIImage systemImageNamed:@"rectangle.stack.fill"];
        cfg.imageProperties.tintColor = [t primaryColor];
        cfg.secondaryText = [NSString stringWithFormat:@"%lu elementos · %@", (unsigned long)[f[@"count"] unsignedIntegerValue], [EWFI18n formatBytes:[f[@"size"] unsignedLongLongValue]]];
    } else if (isContainer) {
        cfg.image = [UIImage systemImageNamed:@"folder.fill"];
        cfg.imageProperties.tintColor = [t primaryColor];
        cfg.secondaryText = [NSString stringWithFormat:@"%@ · %@", [EWFI18n formatBytes:[f[@"size"] unsignedLongLongValue]], vp];
    } else {
        cfg.image = nil;
        cfg.secondaryText = [NSString stringWithFormat:@"%@ · %@", [EWFI18n formatBytes:[f[@"size"] unsignedLongLongValue]], vp];
    }
    cfg.secondaryTextProperties.font = [t captionFontOfSize:12];
    cfg.secondaryTextProperties.color = [t onSurfaceVariantColor];
    cell.contentConfiguration = cfg;
    cell.backgroundColor = [t cardColor];
    cell.accessoryType = isContainer
        ? UITableViewCellAccessoryDisclosureIndicator
        : (marked ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone);
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSDictionary *f = self.displayedRows[indexPath.row];
    if ([f[@"isAlbum"] boolValue] || [f[@"children"] count] > 0) {
        [self.sunburst drillIntoNode:f];
        return;
    }
    [[EWFStats shared] toggleMarkPath:f[@"path"]];
}

@end

#pragma mark - Settings ViewController

@interface EWFSettingsViewController () <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, strong) UITableView *table;
@end

@implementation EWFSettingsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = [EWFI18n tr:@"tab_settings"];
    self.table = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleInsetGrouped];
    self.table.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.table.contentInset = UIEdgeInsetsMake(0, 0, 18, 0);
    self.table.estimatedRowHeight = 52;
    self.table.rowHeight = UITableViewAutomaticDimension;
    self.table.dataSource = self;
    self.table.delegate = self;
    [self.view addSubview:self.table];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:EWFThemeDidChangeNotification object:nil];
    [self applyTheme];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self.table reloadData];
}

- (void)applyTheme {
    EWFThemeEngine *t = [EWFThemeEngine shared];
    self.table.backgroundColor = [UIColor clearColor];
    [t applyBackgroundToView:self.view];
    [self.table reloadData];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 3; }

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) {
        // Regla estricta: selector de colores Monet SOLO cuando hay tema Material You / M3 Expressive seleccionado
        return [EWFThemeEngine shared].isMaterialYouSkin ? 3 : 2;
    }
    if (section == 1) return 4;
    return 2;
}

- (UIView *)monetSwatchRow {
    UIStackView *row = [UIStackView new];
    row.spacing = 8;
    row.distribution = UIStackViewDistributionEqualSpacing;
    row.alignment = UIStackViewAlignmentCenter;
    row.translatesAutoresizingMaskIntoConstraints = NO;
    EWFThemeEngine *t = [EWFThemeEngine shared];
    for (NSNumber *num in [EWFThemeEngine allMonetAccents]) {
        EWFMonetAccent a = (EWFMonetAccent)num.integerValue;
        UIButton *dot = [UIButton buttonWithType:UIButtonTypeCustom];
        dot.backgroundColor = [EWFThemeEngine seedColorForMonet:a];
        dot.layer.cornerCurve = kCACornerCurveCircular;
        dot.layer.cornerRadius = 14.0;
        dot.layer.borderWidth = (t.monetAccent == a) ? 3.0 : 1.0;
        dot.layer.borderColor = (t.monetAccent == a) ? [t onSurfaceColor].CGColor : [UIColor colorWithWhite:1 alpha:0.55].CGColor;
        dot.tag = num.integerValue;
        [dot.widthAnchor constraintEqualToConstant:28].active = YES;
        [dot.heightAnchor constraintEqualToConstant:28].active = YES;
        [dot addTarget:self action:@selector(selectMonetDot:) forControlEvents:UIControlEventTouchUpInside];
        [row addArrangedSubview:dot];
    }
    return row;
}

- (void)selectMonetDot:(UIButton *)btn {
    [EWFThemeEngine shared].monetAccent = (EWFMonetAccent)btn.tag;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [UITableViewCell new];
    EWFThemeEngine *t = [EWFThemeEngine shared];
    UIListContentConfiguration *cfg = [cell defaultContentConfiguration];
    cfg.textProperties.font = [t titleFontOfSize:15];
    cfg.textProperties.color = [t onSurfaceColor];
    cfg.secondaryTextProperties.font = [t captionFontOfSize:12.5];
    cfg.secondaryTextProperties.color = [t onSurfaceVariantColor];
    cell.backgroundColor = [t cardColor];
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryNone;

    if (indexPath.section == 0) {
        if (indexPath.row == 0) {
            cfg.text = [EWFI18n tr:@"theme_design"];
            cfg.secondaryText = [EWFThemeEngine displayNameForSkin:t.selectedSkin];
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        } else if (t.isMaterialYouSkin && indexPath.row == 1) {
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
            UILabel *titleLbl = [UILabel new];
            titleLbl.text = [EWFI18n tr:@"theme_color"];
            titleLbl.font = [t titleFontOfSize:15];
            titleLbl.textColor = [t onSurfaceColor];
            titleLbl.translatesAutoresizingMaskIntoConstraints = NO;
            [cell.contentView addSubview:titleLbl];

            UIView *swatches = [self monetSwatchRow];
            [cell.contentView addSubview:swatches];

            [NSLayoutConstraint activateConstraints:@[
                [titleLbl.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor constant:12],
                [titleLbl.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:20],
                [titleLbl.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-20],
                [swatches.topAnchor constraintEqualToAnchor:titleLbl.bottomAnchor constant:10],
                [swatches.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:20],
                [swatches.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-20],
                [swatches.bottomAnchor constraintEqualToAnchor:cell.contentView.bottomAnchor constant:-12]
            ]];
            return cell;
        } else {
            cfg.text = [EWFI18n tr:@"appearance_mode"];
            NSArray *names = @[@"Sistema", @"Claro", @"Oscuro"];
            cfg.secondaryText = t.isSkeuomorphicIOS6 ? @"Clásico Aqua" : names[(NSUInteger)t.appearanceMode];
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        }
    } else if (indexPath.section == 1) {
        if (indexPath.row == 0) {
            cfg.text = [EWFI18n tr:@"live_notifications"];
            UISwitch *sw = [UISwitch new];
            sw.on = [EWFLiveStatusManager shared].liveNotificationsEnabled;
            sw.onTintColor = [t primaryColor];
            [sw addTarget:self action:@selector(toggleLiveNotif:) forControlEvents:UIControlEventValueChanged];
            cell.accessoryView = sw;
        } else if (indexPath.row == 1) {
            cfg.text = [EWFI18n tr:@"web_auth"];
            cfg.secondaryText = [EWFStats shared].isAuthEnabled ? @"Activada" : @"Desactivada";
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        } else if (indexPath.row == 2) {
            cfg.text = @"Permiso de Fototeca (Fotos)";
            cfg.secondaryText = [[EWFPhotoBridge shared] isAuthorized] ? @"Concedido" : @"Pendiente / Denegado";
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        } else {
            cfg.text = [EWFI18n tr:@"keep_awake"];
            UISwitch *sw = [UISwitch new];
            sw.on = [UIApplication sharedApplication].idleTimerDisabled;
            sw.onTintColor = [t primaryColor];
            [sw addTarget:self action:@selector(toggleAwake:) forControlEvents:UIControlEventValueChanged];
            cell.accessoryView = sw;
        }
    } else {
        if (indexPath.row == 0) {
            cfg.text = @"Documentos en app Archivos";
            cfg.secondaryText = [EWFI18n tr:@"ios_files_hint"];
        } else {
            NSString *ver = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"1.6.0";
            cfg.text = [EWFI18n tr:@"about"];
            cfg.secondaryText = [NSString stringWithFormat:@"Expressive Web Files · v%@ (iOS)", ver];
        }
    }
    cell.contentConfiguration = cfg;
    return cell;
}

- (void)toggleLiveNotif:(UISwitch *)sw { [EWFLiveStatusManager shared].liveNotificationsEnabled = sw.on; }
- (void)toggleAwake:(UISwitch *)sw { [UIApplication sharedApplication].idleTimerDisabled = sw.on; }

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    EWFThemeEngine *t = [EWFThemeEngine shared];

    if (indexPath.section == 0) {
        if (indexPath.row == 0) {
            UIAlertController *sheet = [UIAlertController alertControllerWithTitle:[EWFI18n tr:@"theme_design"] message:nil preferredStyle:UIAlertControllerStyleActionSheet];
            for (NSNumber *num in [EWFThemeEngine allSkinIds]) {
                EWFSkinId sk = (EWFSkinId)num.integerValue;
                NSString *lbl = [EWFThemeEngine displayNameForSkin:sk];
                if (t.selectedSkin == sk) lbl = [NSString stringWithFormat:@"✓ %@", lbl];
                [sheet addAction:[UIAlertAction actionWithTitle:lbl style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
                    t.selectedSkin = sk;
                }]];
            }
            [sheet addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"cancel"] style:UIAlertActionStyleCancel handler:nil]];
            sheet.popoverPresentationController.sourceView = self.view;
            [self presentViewController:sheet animated:YES completion:nil];
        } else if (!(t.isMaterialYouSkin && indexPath.row == 1)) {
            UIAlertController *sheet = [UIAlertController alertControllerWithTitle:[EWFI18n tr:@"appearance_mode"] message:nil preferredStyle:UIAlertControllerStyleActionSheet];
            NSArray *opts = @[@"Sistema", @"Claro", @"Oscuro"];
            for (NSUInteger i = 0; i < opts.count; i++) {
                [sheet addAction:[UIAlertAction actionWithTitle:opts[i] style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
                    t.appearanceMode = (EWFAppearanceMode)i;
                }]];
            }
            [sheet addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"cancel"] style:UIAlertActionStyleCancel handler:nil]];
            sheet.popoverPresentationController.sourceView = self.view;
            [self presentViewController:sheet animated:YES completion:nil];
        }
    } else if (indexPath.section == 1 && indexPath.row == 1) {
        UIAlertController *ac = [UIAlertController alertControllerWithTitle:[EWFI18n tr:@"web_auth"]
                                                                    message:@"Deja vacío para desactivar la contraseña."
                                                             preferredStyle:UIAlertControllerStyleAlert];
        [ac addTextFieldWithConfigurationHandler:^(UITextField *tf) {
            tf.secureTextEntry = YES;
            tf.text = [EWFStats shared].authPassword;
        }];
        [ac addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"cancel"] style:UIAlertActionStyleCancel handler:nil]];
        [ac addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"ok"] style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
            NSString *pw = ac.textFields.firstObject.text ?: @"";
            [EWFStats shared].authPassword = pw;
            [[NSUserDefaults standardUserDefaults] setObject:pw forKey:@"ewf_auth_password"];
            [tableView reloadData];
        }]];
        [self presentViewController:ac animated:YES completion:nil];
    } else if (indexPath.section == 1 && indexPath.row == 2) {
        PHAuthorizationStatus st = [[EWFPhotoBridge shared] authorizationStatus];
        if (st == PHAuthorizationStatusNotDetermined) {
            [[EWFPhotoBridge shared] requestAuthorizationWithCompletion:^(BOOL granted) { [tableView reloadData]; }];
        } else {
            [[UIApplication sharedApplication] openURL:[NSURL URLWithString:UIApplicationOpenSettingsURLString] options:@{} completionHandler:nil];
        }
    }
}

@end
