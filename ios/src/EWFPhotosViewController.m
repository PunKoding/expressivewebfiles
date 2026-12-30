#import "EWFPhotosViewController.h"
#import "EWFPhotoBridge.h"
#import "EWFThemeEngine.h"
#import "EWFRaytracedGlassView.h"
#import "EWFFileOps.h"
#import "EWFZipper.h"
#import "EWFStats.h"
#import "EWFI18n.h"
#import <AVKit/AVKit.h>
#import <Photos/Photos.h>

#pragma mark - Grid Cell

@interface EWFPhotoGridCell : UICollectionViewCell
@property (nonatomic, strong) UIImageView *imageView;
@property (nonatomic, strong) UILabel *badgeLabel;
@property (nonatomic, strong) UIImageView *favIcon;
@property (nonatomic, strong) UIImageView *checkIcon;
@property (nonatomic, strong) UILabel *albumTitle;
@property (nonatomic, strong) UILabel *albumSub;
@property (nonatomic, copy) NSString *representedKey;
@end

@implementation EWFPhotoGridCell

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _imageView = [UIImageView new];
        _imageView.contentMode = UIViewContentModeScaleAspectFill;
        _imageView.clipsToBounds = YES;
        _imageView.translatesAutoresizingMaskIntoConstraints = NO;
        [self.contentView addSubview:_imageView];

        _badgeLabel = [UILabel new];
        _badgeLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightBold];
        _badgeLabel.textColor = [UIColor whiteColor];
        _badgeLabel.backgroundColor = [UIColor colorWithWhite:0 alpha:0.55];
        _badgeLabel.layer.cornerRadius = 6;
        _badgeLabel.clipsToBounds = YES;
        _badgeLabel.textAlignment = NSTextAlignmentCenter;
        _badgeLabel.hidden = YES;
        _badgeLabel.translatesAutoresizingMaskIntoConstraints = NO;
        [self.contentView addSubview:_badgeLabel];

        _favIcon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"heart.fill"]];
        _favIcon.tintColor = [UIColor systemPinkColor];
        _favIcon.hidden = YES;
        _favIcon.translatesAutoresizingMaskIntoConstraints = NO;
        [self.contentView addSubview:_favIcon];

        _checkIcon = [UIImageView new];
        _checkIcon.hidden = YES;
        _checkIcon.translatesAutoresizingMaskIntoConstraints = NO;
        [self.contentView addSubview:_checkIcon];

        _albumTitle = [UILabel new];
        _albumTitle.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
        _albumTitle.hidden = YES;
        _albumTitle.translatesAutoresizingMaskIntoConstraints = NO;
        [self.contentView addSubview:_albumTitle];

        _albumSub = [UILabel new];
        _albumSub.font = [UIFont systemFontOfSize:11 weight:UIFontWeightRegular];
        _albumSub.hidden = YES;
        _albumSub.translatesAutoresizingMaskIntoConstraints = NO;
        [self.contentView addSubview:_albumSub];

        [NSLayoutConstraint activateConstraints:@[
            [_imageView.topAnchor constraintEqualToAnchor:self.contentView.topAnchor],
            [_imageView.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor],
            [_imageView.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor],
            [_imageView.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor],

            [_badgeLabel.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-4],
            [_badgeLabel.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-4],
            [_badgeLabel.widthAnchor constraintGreaterThanOrEqualToConstant:34],

            [_favIcon.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:5],
            [_favIcon.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-5],
            [_favIcon.widthAnchor constraintEqualToConstant:15],
            [_favIcon.heightAnchor constraintEqualToConstant:15],

            [_checkIcon.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-5],
            [_checkIcon.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:5],
            [_checkIcon.widthAnchor constraintEqualToConstant:22],
            [_checkIcon.heightAnchor constraintEqualToConstant:22],

            [_albumTitle.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:6],
            [_albumTitle.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-6],
            [_albumTitle.bottomAnchor constraintEqualToAnchor:_albumSub.topAnchor constant:-1],

            [_albumSub.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:6],
            [_albumSub.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-6],
            [_albumSub.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-6]
        ]];
    }
    return self;
}

- (void)prepareForReuse {
    [super prepareForReuse];
    self.representedKey = @"";
    self.imageView.image = nil;
    self.badgeLabel.hidden = YES;
    self.favIcon.hidden = YES;
    self.checkIcon.hidden = YES;
    self.albumTitle.hidden = YES;
    self.albumSub.hidden = YES;
    self.imageView.alpha = 1.0;
}

@end

#pragma mark - Single Zoomable Lightbox Page

@interface EWFPhotoPageViewController : UIViewController <UIScrollViewDelegate>
@property (nonatomic, assign) NSUInteger pageIndex;
@property (nonatomic, strong) NSMutableDictionary *item;
@property (nonatomic, copy, nullable) void (^onSingleTap)(void);
@property (nonatomic, copy, nullable) void (^onPlayVideo)(NSString *vpath);
@property (nonatomic, strong) UIScrollView *scrollView;
@property (nonatomic, strong) UIImageView *imageView;
@property (nonatomic, strong) UIButton *playBtn;
@end

@implementation EWFPhotoPageViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor clearColor];

    _scrollView = [[UIScrollView alloc] initWithFrame:self.view.bounds];
    _scrollView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _scrollView.minimumZoomScale = 1.0;
    _scrollView.maximumZoomScale = 5.0;
    _scrollView.delegate = self;
    _scrollView.showsHorizontalScrollIndicator = NO;
    _scrollView.showsVerticalScrollIndicator = NO;
    [self.view addSubview:_scrollView];

    _imageView = [[UIImageView alloc] initWithFrame:_scrollView.bounds];
    _imageView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _imageView.contentMode = UIViewContentModeScaleAspectFit;
    _imageView.userInteractionEnabled = YES;
    [_scrollView addSubview:_imageView];

    UITapGestureRecognizer *doubleTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleDoubleTap:)];
    doubleTap.numberOfTapsRequired = 2;
    [_scrollView addGestureRecognizer:doubleTap];

    UITapGestureRecognizer *singleTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleSingleTap)];
    singleTap.numberOfTapsRequired = 1;
    [singleTap requireGestureRecognizerToFail:doubleTap];
    [_scrollView addGestureRecognizer:singleTap];

    BOOL isVideo = [self.item[@"mediaType"] isEqualToString:@"video"];
    if (isVideo) {
        _playBtn = [UIButton buttonWithType:UIButtonTypeSystem];
        UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:54 weight:UIImageSymbolWeightRegular];
        [_playBtn setImage:[UIImage systemImageNamed:@"play.circle.fill" withConfiguration:cfg] forState:UIControlStateNormal];
        _playBtn.tintColor = [UIColor whiteColor];
        _playBtn.translatesAutoresizingMaskIntoConstraints = NO;
        [_playBtn addTarget:self action:@selector(playTapped) forControlEvents:UIControlEventTouchUpInside];
        [self.view addSubview:_playBtn];
        [NSLayoutConstraint activateConstraints:@[
            [_playBtn.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
            [_playBtn.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor]
        ]];
    }

    NSString *vp = self.item[@"path"];
    CGFloat px = MAX(UIScreen.mainScreen.bounds.size.width, UIScreen.mainScreen.bounds.size.height) * UIScreen.mainScreen.scale;
    [[EWFPhotoBridge shared] requestFullImageForVirtualPath:vp targetSize:CGSizeMake(px, px) completion:^(UIImage * _Nullable img) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (img) self.imageView.image = img;
        });
    }];
}

- (UIView *)viewForZoomingInScrollView:(UIScrollView *)scrollView {
    return _imageView;
}

- (void)handleDoubleTap:(UITapGestureRecognizer *)gr {
    if (_scrollView.zoomScale > 1.05) {
        [_scrollView setZoomScale:1.0 animated:YES];
    } else {
        CGPoint pt = [gr locationInView:_imageView];
        CGFloat w = _scrollView.bounds.size.width / 2.6;
        CGFloat h = _scrollView.bounds.size.height / 2.6;
        [_scrollView zoomToRect:CGRectMake(pt.x - w/2, pt.y - h/2, w, h) animated:YES];
    }
}

- (void)handleSingleTap {
    if (self.onSingleTap) self.onSingleTap();
}

- (void)playTapped {
    if (self.onPlayVideo) self.onPlayVideo(self.item[@"path"]);
}

@end

#pragma mark - Lightbox ViewController

@interface EWFPhotoLightboxViewController () <UIPageViewControllerDataSource, UIPageViewControllerDelegate>
@property (nonatomic, strong) NSMutableArray<NSMutableDictionary *> *items;
@property (nonatomic, assign) NSUInteger currentIndex;
@property (nonatomic, strong) UIPageViewController *pageVC;
@property (nonatomic, strong) UIView *topBar;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *subtitleLabel;
@property (nonatomic, strong) UIView *bottomBar;
@property (nonatomic, strong) UIButton *favBtn;
@property (nonatomic, assign) BOOL barsHidden;
@end

@implementation EWFPhotoLightboxViewController

- (instancetype)initWithItems:(NSArray<NSDictionary<NSString *, id> *> *)items initialIndex:(NSUInteger)index {
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        _items = [NSMutableArray arrayWithCapacity:items.count];
        for (NSDictionary *d in items) {
            [_items addObject:[d mutableCopy]];
        }
        _currentIndex = MIN(index, _items.count > 0 ? _items.count - 1 : 0);
        self.modalPresentationStyle = UIModalPresentationFullScreen;
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor blackColor];

    _pageVC = [[UIPageViewController alloc] initWithTransitionStyle:UIPageViewControllerTransitionStyleScroll
                                               navigationOrientation:UIPageViewControllerNavigationOrientationHorizontal
                                                             options:@{UIPageViewControllerOptionInterPageSpacingKey: @16}];
    _pageVC.dataSource = self;
    _pageVC.delegate = self;
    [self addChildViewController:_pageVC];
    _pageVC.view.frame = self.view.bounds;
    _pageVC.view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:_pageVC.view];
    [_pageVC didMoveToParentViewController:self];

    [self setupChrome];
    if (_items.count > 0) {
        EWFPhotoPageViewController *p0 = [self pageForIndex:_currentIndex];
        [_pageVC setViewControllers:@[p0] direction:UIPageViewControllerNavigationDirectionForward animated:NO completion:nil];
        [self updateHeaderAndFav];
    }
}

- (void)setupChrome {
    BOOL isGlass = [[EWFThemeEngine shared] isLiquidGlass];
    _topBar = [UIView new];
    _topBar.backgroundColor = isGlass ? [UIColor clearColor] : [UIColor colorWithWhite:0.05 alpha:0.72];
    _topBar.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:_topBar];
    if (isGlass) {
        EWFGlassBackgroundView *tg = [EWFGlassBackgroundView new];
        tg.translatesAutoresizingMaskIntoConstraints = NO;
        [tg updateWithCornerRadius:0 isDark:YES style:EWFGlassStyleClear interactive:NO];
        [_topBar addSubview:tg];
        [NSLayoutConstraint activateConstraints:@[
            [tg.topAnchor constraintEqualToAnchor:_topBar.topAnchor],
            [tg.leadingAnchor constraintEqualToAnchor:_topBar.leadingAnchor],
            [tg.trailingAnchor constraintEqualToAnchor:_topBar.trailingAnchor],
            [tg.bottomAnchor constraintEqualToAnchor:_topBar.bottomAnchor]
        ]];
    }

    UIButton *closeBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    [closeBtn setImage:[UIImage systemImageNamed:@"xmark.circle.fill"] forState:UIControlStateNormal];
    closeBtn.tintColor = [UIColor whiteColor];
    [closeBtn addTarget:self action:@selector(closeTapped) forControlEvents:UIControlEventTouchUpInside];
    closeBtn.translatesAutoresizingMaskIntoConstraints = NO;

    _titleLabel = [UILabel new];
    _titleLabel.textColor = [UIColor whiteColor];
    _titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    _titleLabel.textAlignment = NSTextAlignmentCenter;

    _subtitleLabel = [UILabel new];
    _subtitleLabel.textColor = [UIColor colorWithWhite:0.8 alpha:1.0];
    _subtitleLabel.font = [UIFont systemFontOfSize:12];
    _subtitleLabel.textAlignment = NSTextAlignmentCenter;

    UIStackView *tStack = [[UIStackView alloc] initWithArrangedSubviews:@[_titleLabel, _subtitleLabel]];
    tStack.axis = UILayoutConstraintAxisVertical;
    tStack.translatesAutoresizingMaskIntoConstraints = NO;

    [_topBar addSubview:closeBtn];
    [_topBar addSubview:tStack];

    _bottomBar = [UIView new];
    _bottomBar.backgroundColor = isGlass ? [UIColor clearColor] : [UIColor colorWithWhite:0.05 alpha:0.78];
    _bottomBar.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:_bottomBar];
    if (isGlass) {
        EWFGlassBackgroundView *bg = [EWFGlassBackgroundView new];
        bg.translatesAutoresizingMaskIntoConstraints = NO;
        [bg updateWithCornerRadius:24.0 isDark:YES style:EWFGlassStyleClear interactive:YES];
        [_bottomBar addSubview:bg];
        [NSLayoutConstraint activateConstraints:@[
            [bg.topAnchor constraintEqualToAnchor:_bottomBar.topAnchor constant:2],
            [bg.leadingAnchor constraintEqualToAnchor:_bottomBar.leadingAnchor constant:12],
            [bg.trailingAnchor constraintEqualToAnchor:_bottomBar.trailingAnchor constant:-12],
            [bg.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-4]
        ]];
    }

    UIButton *shareBtn = [self barIcon:@"square.and.arrow.up" action:@selector(shareTapped)];
    _favBtn = [self barIcon:@"heart" action:@selector(favTapped)];
    UIButton *infoBtn = [self barIcon:@"info.circle" action:@selector(exifTapped)];
    UIButton *moreBtn = [self barIcon:@"ellipsis.circle" action:@selector(moreTapped)];
    UIButton *delBtn = [self barIcon:@"trash" action:@selector(deleteTapped)];
    delBtn.tintColor = [UIColor systemRedColor];

    UIStackView *bStack = [[UIStackView alloc] initWithArrangedSubviews:@[shareBtn, _favBtn, infoBtn, moreBtn, delBtn]];
    bStack.distribution = UIStackViewDistributionFillEqually;
    bStack.translatesAutoresizingMaskIntoConstraints = NO;
    [_bottomBar addSubview:bStack];

    UILayoutGuide *g = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [_topBar.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [_topBar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_topBar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_topBar.bottomAnchor constraintEqualToAnchor:g.topAnchor constant:54],

        [closeBtn.leadingAnchor constraintEqualToAnchor:_topBar.leadingAnchor constant:16],
        [closeBtn.bottomAnchor constraintEqualToAnchor:_topBar.bottomAnchor constant:-10],
        [closeBtn.widthAnchor constraintEqualToConstant:34],
        [closeBtn.heightAnchor constraintEqualToConstant:34],

        [tStack.centerXAnchor constraintEqualToAnchor:_topBar.centerXAnchor],
        [tStack.bottomAnchor constraintEqualToAnchor:_topBar.bottomAnchor constant:-8],
        [tStack.leadingAnchor constraintGreaterThanOrEqualToAnchor:closeBtn.trailingAnchor constant:12],

        [_bottomBar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_bottomBar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_bottomBar.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [_bottomBar.topAnchor constraintEqualToAnchor:g.bottomAnchor constant:-56],

        [bStack.topAnchor constraintEqualToAnchor:_bottomBar.topAnchor constant:6],
        [bStack.leadingAnchor constraintEqualToAnchor:_bottomBar.leadingAnchor constant:12],
        [bStack.trailingAnchor constraintEqualToAnchor:_bottomBar.trailingAnchor constant:-12],
        [bStack.heightAnchor constraintEqualToConstant:44]
    ]];
}

- (UIButton *)barIcon:(NSString *)sym action:(SEL)sel {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setImage:[UIImage systemImageNamed:sym] forState:UIControlStateNormal];
    b.tintColor = [UIColor whiteColor];
    [b addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];
    return b;
}

- (EWFPhotoPageViewController *)pageForIndex:(NSUInteger)idx {
    EWFPhotoPageViewController *p = [EWFPhotoPageViewController new];
    p.pageIndex = idx;
    p.item = _items[idx];
    __weak typeof(self) ws = self;
    p.onSingleTap = ^{ [ws toggleBars]; };
    p.onPlayVideo = ^(NSString *vp) { [ws playVideoAtPath:vp]; };
    return p;
}

- (void)toggleBars {
    _barsHidden = !_barsHidden;
    [UIView animateWithDuration:0.22 animations:^{
        self->_topBar.alpha = self->_barsHidden ? 0.0 : 1.0;
        self->_bottomBar.alpha = self->_barsHidden ? 0.0 : 1.0;
        self.view.backgroundColor = self->_barsHidden ? [UIColor blackColor] : [UIColor colorWithWhite:0.06 alpha:1.0];
    }];
}

- (void)updateHeaderAndFav {
    if (_currentIndex >= _items.count) return;
    NSDictionary *it = _items[_currentIndex];
    _titleLabel.text = it[@"name"];
    int64_t ms = [it[@"mtime"] longLongValue];
    NSString *dateStr = ms > 0
        ? [NSDateFormatter localizedStringFromDate:[NSDate dateWithTimeIntervalSince1970:(ms/1000.0)] dateStyle:NSDateFormatterMediumStyle timeStyle:NSDateFormatterShortStyle]
        : @"";
    _subtitleLabel.text = [NSString stringWithFormat:@"%@ · %@", [EWFI18n formatBytes:[it[@"size"] unsignedLongLongValue]], dateStr];
    BOOL fav = [it[@"favorite"] boolValue];
    [_favBtn setImage:[UIImage systemImageNamed:(fav ? @"heart.fill" : @"heart")] forState:UIControlStateNormal];
    _favBtn.tintColor = fav ? [UIColor systemPinkColor] : [UIColor whiteColor];
}

- (UIViewController *)pageViewController:(UIPageViewController *)pvc viewControllerBeforeViewController:(UIViewController *)vc {
    NSUInteger idx = ((EWFPhotoPageViewController *)vc).pageIndex;
    if (idx == 0) return nil;
    return [self pageForIndex:idx - 1];
}

- (UIViewController *)pageViewController:(UIPageViewController *)pvc viewControllerAfterViewController:(UIViewController *)vc {
    NSUInteger idx = ((EWFPhotoPageViewController *)vc).pageIndex;
    if (idx + 1 >= _items.count) return nil;
    return [self pageForIndex:idx + 1];
}

- (void)pageViewController:(UIPageViewController *)pvc didFinishAnimating:(BOOL)finished previousViewControllers:(NSArray<UIViewController *> *)prev transitionCompleted:(BOOL)completed {
    if (completed) {
        EWFPhotoPageViewController *cur = pvc.viewControllers.firstObject;
        _currentIndex = cur.pageIndex;
        [self updateHeaderAndFav];
    }
}

- (void)closeTapped {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)playVideoAtPath:(NSString *)vp {
    [[EWFPhotoBridge shared] requestPlayerItemForVirtualPath:vp completion:^(AVPlayerItem * _Nullable item) {
        if (!item) return;
        AVPlayer *pl = [AVPlayer playerWithPlayerItem:item];
        AVPlayerViewController *av = [AVPlayerViewController new];
        av.player = pl;
        [self presentViewController:av animated:YES completion:^{ [pl play]; }];
    }];
}

- (void)shareTapped {
    if (_currentIndex >= _items.count) return;
    NSString *vp = _items[_currentIndex][@"path"];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSURL *u = [[EWFPhotoBridge shared] exportOriginalToTempFileForVirtualPath:vp error:nil];
        if (!u) return;
        dispatch_async(dispatch_get_main_queue(), ^{
            UIActivityViewController *av = [[UIActivityViewController alloc] initWithActivityItems:@[u] applicationActivities:nil];
            av.popoverPresentationController.sourceView = self->_bottomBar;
            [self presentViewController:av animated:YES completion:nil];
        });
    });
}

- (void)favTapped {
    if (_currentIndex >= _items.count) return;
    NSMutableDictionary *it = _items[_currentIndex];
    BOOL nextFav = ![it[@"favorite"] boolValue];
    NSString *vp = it[@"path"];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BOOL ok = [[EWFPhotoBridge shared] setFavorite:nextFav forVirtualPath:vp error:nil];
        dispatch_async(dispatch_get_main_queue(), ^{
            if (ok) {
                it[@"favorite"] = @(nextFav);
                [self updateHeaderAndFav];
                if (self.onLibraryChanged) self.onLibraryChanged();
            }
        });
    });
}

- (void)exifTapped {
    if (_currentIndex >= _items.count) return;
    NSString *vp = _items[_currentIndex][@"path"];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSDictionary *m = [[EWFPhotoBridge shared] detailedExifMetadataForVirtualPath:vp];
        NSMutableArray *lines = [NSMutableArray array];
        if (m[@"date"]) [lines addObject:[NSString stringWithFormat:@"📅 %@", m[@"date"]]];
        if (m[@"dimensions"]) [lines addObject:[NSString stringWithFormat:@"📐 %@ (%@)", m[@"dimensions"], m[@"size"] ?: @""]];
        if (m[@"camera"]) [lines addObject:[NSString stringWithFormat:@"📷 %@", m[@"camera"]]];
        if (m[@"lens"]) [lines addObject:[NSString stringWithFormat:@"🔭 %@", m[@"lens"]]];
        if (m[@"iso"] || m[@"aperture"] || m[@"shutter"]) {
            [lines addObject:[NSString stringWithFormat:@"⚙️ %@ · %@ · %@", m[@"iso"] ?: @"", m[@"aperture"] ?: @"", m[@"shutter"] ?: @""]];
        }
        if (m[@"location"]) [lines addObject:[NSString stringWithFormat:@"📍 GPS: %@", m[@"location"]]];
        dispatch_async(dispatch_get_main_queue(), ^{
            UIAlertController *ac = [UIAlertController alertControllerWithTitle:[EWFI18n tr:@"photo_exif"]
                                                                        message:[lines componentsJoinedByString:@"\n"]
                                                                 preferredStyle:UIAlertControllerStyleAlert];
            [ac addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"ok"] style:UIAlertActionStyleDefault handler:nil]];
            [self presentViewController:ac animated:YES completion:nil];
        });
    });
}

- (void)moreTapped {
    if (_currentIndex >= _items.count) return;
    NSString *vp = _items[_currentIndex][@"path"];
    UIAlertController *ac = [UIAlertController alertControllerWithTitle:_items[_currentIndex][@"name"] message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    [ac addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"add_to_album"] style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
        [self pickAlbumAndAdd:@[vp]];
    }]];
    [ac addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"copy_to_docs"] style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            [EWFFileOps copyVirtualPaths:@[vp] toDir:@"" move:NO error:nil];
        });
    }]];
    [ac addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"duplicate_photo"] style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            [[EWFPhotoBridge shared] duplicateVirtualPath:vp error:nil];
            dispatch_async(dispatch_get_main_queue(), ^{
                if (self.onLibraryChanged) self.onLibraryChanged();
            });
        });
    }]];
    BOOL marked = [[EWFStats shared] isPathMarked:vp];
    [ac addAction:[UIAlertAction actionWithTitle:(marked ? [EWFI18n tr:@"marked_delete"] : [EWFI18n tr:@"mark_delete"]) style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
        [[EWFStats shared] toggleMarkPath:vp];
    }]];
    [ac addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"cancel"] style:UIAlertActionStyleCancel handler:nil]];
    ac.popoverPresentationController.sourceView = _bottomBar;
    [self presentViewController:ac animated:YES completion:nil];
}

- (void)pickAlbumAndAdd:(NSArray<NSString *> *)vpaths {
    NSArray *albums = [[EWFPhotoBridge shared] listEntriesAtVirtualPath:@"@photos"];
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:[EWFI18n tr:@"add_to_album"] message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    for (NSDictionary *alb in albums) {
        if (![alb[@"isUserAlbum"] boolValue]) continue;
        [sheet addAction:[UIAlertAction actionWithTitle:alb[@"name"] style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
            [[EWFPhotoBridge shared] addVirtualPaths:vpaths toAlbumPath:alb[@"path"] error:nil];
            if (self.onLibraryChanged) self.onLibraryChanged();
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"cancel"] style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = _bottomBar;
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)deleteTapped {
    if (_currentIndex >= _items.count) return;
    NSString *vp = _items[_currentIndex][@"path"];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BOOL ok = [[EWFPhotoBridge shared] deleteVirtualPaths:@[vp] error:nil];
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!ok) return;
            [self->_items removeObjectAtIndex:self->_currentIndex];
            if (self.onLibraryChanged) self.onLibraryChanged();
            if (self->_items.count == 0) {
                [self closeTapped];
                return;
            }
            if (self->_currentIndex >= self->_items.count) self->_currentIndex = self->_items.count - 1;
            [self->_pageVC setViewControllers:@[[self pageForIndex:self->_currentIndex]] direction:UIPageViewControllerNavigationDirectionForward animated:NO completion:nil];
            [self updateHeaderAndFav];
        });
    });
}

@end

#pragma mark - Photos Grid & Albums Controller

@interface EWFPhotosViewController () <UICollectionViewDataSource, UICollectionViewDelegateFlowLayout>
@property (nonatomic, strong) UISegmentedControl *modeSeg;
@property (nonatomic, strong) UILabel *albumHeaderLabel;
@property (nonatomic, strong) UIButton *densityBtn;
@property (nonatomic, strong) UIButton *createAlbumBtn;
@property (nonatomic, strong) UIButton *selectBtn;
@property (nonatomic, strong) UICollectionView *collectionView;
@property (nonatomic, strong) UIView *authCard;
@property (nonatomic, strong) UIView *batchBar;

@property (nonatomic, assign) BOOL albumsMode;
@property (nonatomic, assign) NSInteger columns;
@property (nonatomic, assign) BOOL selectMode;
@property (nonatomic, copy) NSString *currentAlbumPath;
@property (nonatomic, copy) NSString *searchQuery;
@property (nonatomic, copy) NSArray<NSDictionary *> *items;
@property (nonatomic, strong) NSMutableSet<NSString *> *selectedPaths;
@property (nonatomic, strong) NSCache<NSString *, UIImage *> *thumbCache;
@end

@implementation EWFPhotosViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    _columns = 3;
    _selectedPaths = [NSMutableSet set];
    _thumbCache = [NSCache new];
    _thumbCache.countLimit = 500;
    _currentAlbumPath = self.initialAlbumPath ?: [NSString stringWithFormat:@"@photos/%@", [EWFI18n tr:@"photos_all"]];

    [self buildUI];
    [self applyTheme];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:EWFThemeDidChangeNotification object:nil];
    [self reloadPhotosData];
}

- (void)buildUI {
    _modeSeg = [[UISegmentedControl alloc] initWithItems:@[[EWFI18n tr:@"photos_tab_all"], [EWFI18n tr:@"photos_tab_albums"]]];
    _modeSeg.selectedSegmentIndex = 0;
    [_modeSeg addTarget:self action:@selector(modeChanged) forControlEvents:UIControlEventValueChanged];

    _densityBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    [_densityBtn setImage:[UIImage systemImageNamed:@"square.grid.3x3"] forState:UIControlStateNormal];
    [_densityBtn addTarget:self action:@selector(toggleDensity) forControlEvents:UIControlEventTouchUpInside];

    _createAlbumBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    [_createAlbumBtn setImage:[UIImage systemImageNamed:@"rectangle.stack.badge.plus"] forState:UIControlStateNormal];
    [_createAlbumBtn addTarget:self action:@selector(promptNewAlbum) forControlEvents:UIControlEventTouchUpInside];

    _selectBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    [_selectBtn setTitle:[EWFI18n tr:@"select"] forState:UIControlStateNormal];
    _selectBtn.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
    [_selectBtn addTarget:self action:@selector(toggleSelect) forControlEvents:UIControlEventTouchUpInside];

    UIStackView *topRow = [[UIStackView alloc] initWithArrangedSubviews:@[_modeSeg, _densityBtn, _createAlbumBtn, _selectBtn]];
    topRow.spacing = 8;
    topRow.alignment = UIStackViewAlignmentCenter;
    topRow.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:topRow];

    _albumHeaderLabel = [UILabel new];
    _albumHeaderLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
    _albumHeaderLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:_albumHeaderLabel];

    UICollectionViewFlowLayout *fl = [UICollectionViewFlowLayout new];
    fl.minimumInteritemSpacing = 2;
    fl.minimumLineSpacing = 2;
    _collectionView = [[UICollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:fl];
    _collectionView.dataSource = self;
    _collectionView.delegate = self;
    _collectionView.backgroundColor = [UIColor clearColor];
    [_collectionView registerClass:[EWFPhotoGridCell class] forCellWithReuseIdentifier:@"pcell"];
    _collectionView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:_collectionView];

    // Auth Card
    _authCard = [UIView new];
    _authCard.hidden = YES;
    _authCard.translatesAutoresizingMaskIntoConstraints = NO;
    UILabel *am = [UILabel new];
    am.text = [EWFI18n tr:@"photos_access_msg"];
    am.numberOfLines = 0;
    am.textAlignment = NSTextAlignmentCenter;
    am.translatesAutoresizingMaskIntoConstraints = NO;
    UIButton *ab = [UIButton buttonWithType:UIButtonTypeSystem];
    [ab setTitle:[EWFI18n tr:@"grant_access"] forState:UIControlStateNormal];
    ab.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightBold];
    [ab addTarget:self action:@selector(requestAuth) forControlEvents:UIControlEventTouchUpInside];
    ab.translatesAutoresizingMaskIntoConstraints = NO;
    [_authCard addSubview:am];
    [_authCard addSubview:ab];
    [self.view addSubview:_authCard];

    // Batch toolbar
    _batchBar = [UIView new];
    _batchBar.hidden = YES;
    _batchBar.translatesAutoresizingMaskIntoConstraints = NO;
    UIStackView *bs = [UIStackView new];
    bs.distribution = UIStackViewDistributionFillEqually;
    bs.translatesAutoresizingMaskIntoConstraints = NO;
    NSArray *syms = @[@"square.and.arrow.up", @"heart", @"folder.badge.plus", @"doc.on.doc", @"trash"];
    for (NSUInteger i = 0; i < syms.count; i++) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
        [b setImage:[UIImage systemImageNamed:syms[i]] forState:UIControlStateNormal];
        b.tintColor = (i == 4) ? [UIColor systemRedColor] : [UIColor whiteColor];
        b.tag = (NSInteger)i;
        [b addTarget:self action:@selector(batchAction:) forControlEvents:UIControlEventTouchUpInside];
        [bs addArrangedSubview:b];
    }
    [_batchBar addSubview:bs];
    [self.view addSubview:_batchBar];

    [NSLayoutConstraint activateConstraints:@[
        [topRow.topAnchor constraintEqualToAnchor:self.view.topAnchor constant:6],
        [topRow.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:14],
        [topRow.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-14],

        [_albumHeaderLabel.topAnchor constraintEqualToAnchor:topRow.bottomAnchor constant:4],
        [_albumHeaderLabel.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:14],
        [_albumHeaderLabel.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-14],

        [_collectionView.topAnchor constraintEqualToAnchor:_albumHeaderLabel.bottomAnchor constant:6],
        [_collectionView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_collectionView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_collectionView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],

        [_authCard.centerYAnchor constraintEqualToAnchor:_collectionView.centerYAnchor],
        [_authCard.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:24],
        [_authCard.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-24],
        [am.topAnchor constraintEqualToAnchor:_authCard.topAnchor constant:20],
        [am.leadingAnchor constraintEqualToAnchor:_authCard.leadingAnchor constant:16],
        [am.trailingAnchor constraintEqualToAnchor:_authCard.trailingAnchor constant:-16],
        [ab.topAnchor constraintEqualToAnchor:am.bottomAnchor constant:12],
        [ab.centerXAnchor constraintEqualToAnchor:_authCard.centerXAnchor],
        [ab.bottomAnchor constraintEqualToAnchor:_authCard.bottomAnchor constant:-16],

        [_batchBar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_batchBar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_batchBar.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor],
        [_batchBar.heightAnchor constraintEqualToConstant:50],
        [bs.topAnchor constraintEqualToAnchor:_batchBar.topAnchor],
        [bs.leadingAnchor constraintEqualToAnchor:_batchBar.leadingAnchor],
        [bs.trailingAnchor constraintEqualToAnchor:_batchBar.trailingAnchor],
        [bs.bottomAnchor constraintEqualToAnchor:_batchBar.bottomAnchor]
    ]];
}

- (void)applyTheme {
    EWFThemeEngine *t = [EWFThemeEngine shared];
    [t applyBackgroundToView:self.view];
    [t styleCardView:_authCard];
    _albumHeaderLabel.textColor = [t secondaryTextColor];
    _batchBar.backgroundColor = [t accentColor];
    self.view.tintColor = [t accentColor];
}

- (void)reloadPhotosData {
    if (![[EWFPhotoBridge shared] isAuthorized]) {
        _authCard.hidden = NO;
        _items = @[];
        [_collectionView reloadData];
        return;
    }
    _authCard.hidden = YES;

    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSArray *list = nil;
        if (self.searchQuery.length) {
            list = [[EWFPhotoBridge shared] searchPhotosWithQuery:self.searchQuery];
        } else if (self.albumsMode) {
            list = [[EWFPhotoBridge shared] listEntriesAtVirtualPath:@"@photos"];
        } else {
            list = [[EWFPhotoBridge shared] listEntriesAtVirtualPath:self.currentAlbumPath];
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            self.items = list;
            self.albumHeaderLabel.text = self.albumsMode
                ? [EWFI18n tr:@"photos_tab_albums"]
                : [NSString stringWithFormat:@"%@ (%lu)", self.currentAlbumPath.lastPathComponent, (unsigned long)list.count];
            [self.collectionView reloadData];
        });
    });
}

- (void)applySearchQuery:(nullable NSString *)query {
    _searchQuery = query ?: @"";
    if (_searchQuery.length) _albumsMode = NO;
    [self reloadPhotosData];
}

- (void)modeChanged {
    _albumsMode = (_modeSeg.selectedSegmentIndex == 1);
    _selectMode = NO;
    [_selectedPaths removeAllObjects];
    _batchBar.hidden = YES;
    [_selectBtn setTitle:[EWFI18n tr:@"select"] forState:UIControlStateNormal];
    [self reloadPhotosData];
}

- (void)toggleDensity {
    _columns = (_columns == 3) ? 4 : 3;
    [_densityBtn setImage:[UIImage systemImageNamed:(_columns == 4 ? @"square.grid.4x3.fill" : @"square.grid.3x3")] forState:UIControlStateNormal];
    [_collectionView.collectionViewLayout invalidateLayout];
}

- (void)toggleSelect {
    if (_albumsMode) return;
    _selectMode = !_selectMode;
    if (!_selectMode) [_selectedPaths removeAllObjects];
    _batchBar.hidden = !_selectMode;
    [_selectBtn setTitle:(_selectMode ? [EWFI18n tr:@"done"] : [EWFI18n tr:@"select"]) forState:UIControlStateNormal];
    [_collectionView reloadData];
}

- (void)promptNewAlbum {
    UIAlertController *ac = [UIAlertController alertControllerWithTitle:[EWFI18n tr:@"new_album"] message:nil preferredStyle:UIAlertControllerStyleAlert];
    [ac addTextFieldWithConfigurationHandler:^(UITextField *tf) { tf.placeholder = @"Mi Álbum"; }];
    [ac addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"cancel"] style:UIAlertActionStyleCancel handler:nil]];
    [ac addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"ok"] style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
        NSString *name = ac.textFields.firstObject.text;
        if (!name.length) return;
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            [[EWFPhotoBridge shared] createAlbumNamed:name error:nil];
            dispatch_async(dispatch_get_main_queue(), ^{ [self reloadPhotosData]; });
        });
    }]];
    [self presentViewController:ac animated:YES completion:nil];
}

- (void)requestAuth {
    PHAuthorizationStatus st = [[EWFPhotoBridge shared] authorizationStatus];
    if (st == PHAuthorizationStatusDenied || st == PHAuthorizationStatusRestricted) {
        [[UIApplication sharedApplication] openURL:[NSURL URLWithString:UIApplicationOpenSettingsURLString] options:@{} completionHandler:nil];
        return;
    }
    [[EWFPhotoBridge shared] requestAuthorizationWithCompletion:^(BOOL granted) {
        [self reloadPhotosData];
    }];
}

- (void)batchAction:(UIButton *)sender {
    NSArray *paths = _selectedPaths.allObjects;
    if (!paths.count) return;
    if (sender.tag == 0) {
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            NSMutableArray<NSURL *> *urls = [NSMutableArray array];
            for (NSString *vp in paths) {
                NSURL *u = [[EWFPhotoBridge shared] exportOriginalToTempFileForVirtualPath:vp error:nil];
                if (u) [urls addObject:u];
            }
            if (!urls.count) return;
            dispatch_async(dispatch_get_main_queue(), ^{
                UIActivityViewController *av = [[UIActivityViewController alloc] initWithActivityItems:urls applicationActivities:nil];
                av.popoverPresentationController.sourceView = self->_batchBar;
                [self presentViewController:av animated:YES completion:nil];
            });
        });
    } else if (sender.tag == 1) {
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            for (NSString *vp in paths) [[EWFPhotoBridge shared] setFavorite:YES forVirtualPath:vp error:nil];
            dispatch_async(dispatch_get_main_queue(), ^{ [self toggleSelect]; [self reloadPhotosData]; });
        });
    } else if (sender.tag == 2) {
        NSArray *albums = [[EWFPhotoBridge shared] listEntriesAtVirtualPath:@"@photos"];
        UIAlertController *sheet = [UIAlertController alertControllerWithTitle:[EWFI18n tr:@"add_to_album"] message:nil preferredStyle:UIAlertControllerStyleActionSheet];
        for (NSDictionary *alb in albums) {
            if (![alb[@"isUserAlbum"] boolValue]) continue;
            [sheet addAction:[UIAlertAction actionWithTitle:alb[@"name"] style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
                [[EWFPhotoBridge shared] addVirtualPaths:paths toAlbumPath:alb[@"path"] error:nil];
                [self toggleSelect];
            }]];
        }
        [sheet addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"cancel"] style:UIAlertActionStyleCancel handler:nil]];
        sheet.popoverPresentationController.sourceView = _batchBar;
        [self presentViewController:sheet animated:YES completion:nil];
    } else if (sender.tag == 3) {
        UIAlertController *ac = [UIAlertController alertControllerWithTitle:nil message:nil preferredStyle:UIAlertControllerStyleActionSheet];
        [ac addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"copy_to_docs"] style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
            dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
                [EWFFileOps copyVirtualPaths:paths toDir:@"" move:NO error:nil];
                dispatch_async(dispatch_get_main_queue(), ^{ [self toggleSelect]; });
            });
        }]];
        [ac addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"compress_zip"] style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
            dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
                [EWFZipper createZipAtVirtualPath:@"Fotos.zip" fromVirtualPaths:paths error:nil];
                dispatch_async(dispatch_get_main_queue(), ^{ [self toggleSelect]; });
            });
        }]];
        [ac addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"mark_delete"] style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
            for (NSString *vp in paths) if (![[EWFStats shared] isPathMarked:vp]) [[EWFStats shared] toggleMarkPath:vp];
            [self toggleSelect];
        }]];
        [ac addAction:[UIAlertAction actionWithTitle:[EWFI18n tr:@"cancel"] style:UIAlertActionStyleCancel handler:nil]];
        ac.popoverPresentationController.sourceView = _batchBar;
        [self presentViewController:ac animated:YES completion:nil];
    } else if (sender.tag == 4) {
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            [[EWFPhotoBridge shared] deleteVirtualPaths:paths error:nil];
            dispatch_async(dispatch_get_main_queue(), ^{
                [self toggleSelect];
                [self reloadPhotosData];
            });
        });
    }
}

#pragma mark - UICollectionView

- (NSInteger)collectionView:(UICollectionView *)collectionView numberOfItemsInSection:(NSInteger)section {
    return _items.count;
}

- (CGSize)collectionView:(UICollectionView *)cv layout:(UICollectionViewLayout *)layout sizeForItemAtIndexPath:(NSIndexPath *)indexPath {
    CGFloat w = cv.bounds.size.width;
    if (_albumsMode) {
        CGFloat side = floor((w - 36.0) / 2.0);
        return CGSizeMake(side, side + 36.0);
    }
    CGFloat side = floor((w - (_columns - 1) * 2.0) / _columns);
    return CGSizeMake(side, side);
}

- (UIEdgeInsets)collectionView:(UICollectionView *)cv layout:(UICollectionViewLayout *)layout insetForSectionAtIndex:(NSInteger)section {
    return _albumsMode ? UIEdgeInsetsMake(8, 14, 16, 14) : UIEdgeInsetsMake(0, 0, _selectMode ? 60 : 8, 0);
}

- (UICollectionViewCell *)collectionView:(UICollectionView *)cv cellForItemAtIndexPath:(NSIndexPath *)indexPath {
    EWFPhotoGridCell *cell = [cv dequeueReusableCellWithReuseIdentifier:@"pcell" forIndexPath:indexPath];
    NSDictionary *it = _items[indexPath.row];
    EWFThemeEngine *t = [EWFThemeEngine shared];

    if (_albumsMode) {
        cell.layer.cornerRadius = MIN(16.0, [t cardCornerRadius]);
        cell.clipsToBounds = YES;
        cell.backgroundColor = [t cardColor];
        cell.albumTitle.hidden = NO;
        cell.albumSub.hidden = NO;
        cell.albumTitle.text = it[@"name"];
        cell.albumTitle.textColor = [t textColor];
        cell.albumSub.text = [NSString stringWithFormat:@"%@ elementos", it[@"count"] ?: @0];
        cell.albumSub.textColor = [t secondaryTextColor];

        NSString *covId = it[@"coverAssetId"] ?: @"";
        cell.representedKey = covId;
        UIImage *cached = covId.length ? [_thumbCache objectForKey:covId] : nil;
        if (cached) {
            cell.imageView.image = cached;
        } else if (covId.length) {
            PHAsset *a = [PHAsset fetchAssetsWithLocalIdentifiers:@[covId] options:nil].firstObject;
            [[EWFPhotoBridge shared] requestThumbnailImageForAsset:a targetSize:CGSizeMake(300, 300) completion:^(UIImage * _Nullable img) {
                if (!img) return;
                [self.thumbCache setObject:img forKey:covId];
                dispatch_async(dispatch_get_main_queue(), ^{
                    if ([cell.representedKey isEqualToString:covId]) cell.imageView.image = img;
                });
            }];
        }
        return cell;
    }

    cell.layer.cornerRadius = 0;
    cell.backgroundColor = [t secondaryCardColor];
    NSString *vp = it[@"path"];
    NSString *aid = it[@"assetId"] ?: vp;
    cell.representedKey = aid;

    BOOL isVideo = [it[@"mediaType"] isEqualToString:@"video"];
    if (isVideo) {
        int sec = (int)llround([it[@"duration"] doubleValue]);
        cell.badgeLabel.text = [NSString stringWithFormat:@" %d:%02d ", sec / 60, sec % 60];
        cell.badgeLabel.hidden = NO;
    }
    cell.favIcon.hidden = ![it[@"favorite"] boolValue];

    if (_selectMode) {
        BOOL sel = [_selectedPaths containsObject:vp];
        cell.checkIcon.hidden = NO;
        cell.checkIcon.image = [UIImage systemImageNamed:(sel ? @"checkmark.circle.fill" : @"circle")];
        cell.checkIcon.tintColor = sel ? [t accentColor] : [UIColor whiteColor];
        cell.imageView.alpha = sel ? 0.65 : 1.0;
    }

    UIImage *cached = [_thumbCache objectForKey:aid];
    if (cached) {
        cell.imageView.image = cached;
    } else if (aid.length) {
        PHAsset *a = [PHAsset fetchAssetsWithLocalIdentifiers:@[aid] options:nil].firstObject;
        [[EWFPhotoBridge shared] requestThumbnailImageForAsset:a targetSize:CGSizeMake(260, 260) completion:^(UIImage * _Nullable img) {
            if (!img) return;
            [self.thumbCache setObject:img forKey:aid];
            dispatch_async(dispatch_get_main_queue(), ^{
                if ([cell.representedKey isEqualToString:aid]) cell.imageView.image = img;
            });
        }];
    }
    return cell;
}

- (void)collectionView:(UICollectionView *)cv didSelectItemAtIndexPath:(NSIndexPath *)indexPath {
    NSDictionary *it = _items[indexPath.row];
    if (_albumsMode) {
        _currentAlbumPath = it[@"path"];
        _albumsMode = NO;
        _modeSeg.selectedSegmentIndex = 0;
        [self reloadPhotosData];
        return;
    }
    NSString *vp = it[@"path"];
    if (_selectMode) {
        if ([_selectedPaths containsObject:vp]) [_selectedPaths removeObject:vp];
        else [_selectedPaths addObject:vp];
        [cv reloadItemsAtIndexPaths:@[indexPath]];
        return;
    }

    EWFPhotoLightboxViewController *lb = [[EWFPhotoLightboxViewController alloc] initWithItems:_items initialIndex:(NSUInteger)indexPath.row];
    __weak typeof(self) ws = self;
    lb.onLibraryChanged = ^{ [ws reloadPhotosData]; };
    [self presentViewController:lb animated:YES completion:nil];
}

@end
