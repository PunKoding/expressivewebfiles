#import "EWFCustomNavChrome.h"
#import "EWFThemeEngine.h"
#import "EWFRaytracedGlassView.h"
#import "EWFI18n.h"
#import "EWFStats.h"
#import <QuartzCore/QuartzCore.h>

#pragma mark - Material Tab Item View

@interface EWFCustomTabBarItemView : UIControl
@property (nonatomic, assign) NSUInteger index;
@property (nonatomic, strong) UIView *iconPill;
@property (nonatomic, strong) UIImageView *iconView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UIView *fullPillBg;
@end

@implementation EWFCustomTabBarItemView

- (instancetype)initWithTitle:(NSString *)title symbol:(NSString *)sym index:(NSUInteger)idx {
    self = [super initWithFrame:CGRectZero];
    if (self) {
        _index = idx;

        _fullPillBg = [UIView new];
        _fullPillBg.userInteractionEnabled = NO;
        _fullPillBg.layer.cornerCurve = kCACornerCurveCircular;
        _fullPillBg.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_fullPillBg];

        _iconPill = [UIView new];
        _iconPill.userInteractionEnabled = NO;
        _iconPill.layer.cornerCurve = kCACornerCurveCircular;
        _iconPill.translatesAutoresizingMaskIntoConstraints = NO;

        UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:16.5 weight:UIImageSymbolWeightSemibold];
        _iconView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:sym withConfiguration:cfg]];
        _iconView.contentMode = UIViewContentModeScaleAspectFit;
        _iconView.translatesAutoresizingMaskIntoConstraints = NO;
        [_iconPill addSubview:_iconView];

        _titleLabel = [UILabel new];
        _titleLabel.text = title;
        _titleLabel.textAlignment = NSTextAlignmentCenter;
        _titleLabel.adjustsFontSizeToFitWidth = YES;
        _titleLabel.minimumScaleFactor = 0.65;
        _titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        _titleLabel.translatesAutoresizingMaskIntoConstraints = NO;

        UIStackView *st = [[UIStackView alloc] initWithArrangedSubviews:@[_iconPill, _titleLabel]];
        st.axis = UILayoutConstraintAxisVertical;
        st.alignment = UIStackViewAlignmentCenter;
        st.spacing = 2.0;
        st.userInteractionEnabled = NO;
        st.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:st];

        [NSLayoutConstraint activateConstraints:@[
            [_fullPillBg.topAnchor constraintEqualToAnchor:self.topAnchor constant:2],
            [_fullPillBg.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-2],
            [_fullPillBg.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:2],
            [_fullPillBg.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-2],

            [_iconPill.widthAnchor constraintEqualToConstant:52],
            [_iconPill.heightAnchor constraintEqualToConstant:28],
            [_iconView.centerXAnchor constraintEqualToAnchor:_iconPill.centerXAnchor],
            [_iconView.centerYAnchor constraintEqualToAnchor:_iconPill.centerYAnchor],

            [st.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
            [st.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:4],
            [st.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-4]
        ]];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    _fullPillBg.layer.cornerCurve = kCACornerCurveCircular;
    _fullPillBg.layer.cornerRadius = MIN(_fullPillBg.bounds.size.width, _fullPillBg.bounds.size.height) * 0.5;
    _iconPill.layer.cornerCurve = kCACornerCurveCircular;
    _iconPill.layer.cornerRadius = MIN(_iconPill.bounds.size.width, _iconPill.bounds.size.height) * 0.5;
}

@end

#pragma mark - EWFCustomTabBarView (Telegram LiquidLens + Material You + Material 3 Expressive)

@interface EWFCustomTabBarView () <UIGestureRecognizerDelegate>
@property (nonatomic, strong) UIView *containerView;

// Material You / Material Expressive stack
@property (nonatomic, strong) UIStackView *materialStack;
@property (nonatomic, strong) NSMutableArray<EWFCustomTabBarItemView *> *materialItems;

// Telegram Liquid Glass + LiquidLens stack
@property (nonatomic, strong) EWFGlassBackgroundView *glassPanelBg;
@property (nonatomic, strong) UIImageView *restingTintBlob;
@property (nonatomic, strong) EWFGlassBackgroundView *liftedLensView;
@property (nonatomic, strong) UIStackView *glassItemsStack;
@property (nonatomic, strong) NSMutableArray<EWFCustomTabBarItemView *> *glassItems;
@property (nonatomic, assign) BOOL isLifted;
@property (nonatomic, assign) CGFloat lensCenterX;

@property (nonatomic, strong) NSLayoutConstraint *topPadConstraint;
@property (nonatomic, strong) NSLayoutConstraint *bottomPadConstraint;
@property (nonatomic, strong) NSLayoutConstraint *leadingPadConstraint;
@property (nonatomic, strong) NSLayoutConstraint *trailingPadConstraint;
@property (nonatomic, strong) NSLayoutConstraint *materialStackTop;
@property (nonatomic, strong) NSLayoutConstraint *materialStackBottom;
@property (nonatomic, strong) NSLayoutConstraint *materialStackLeading;
@property (nonatomic, strong) NSLayoutConstraint *materialStackTrailing;
@end

@implementation EWFCustomTabBarView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.translatesAutoresizingMaskIntoConstraints = NO;
        self.backgroundColor = [UIColor clearColor];

        _containerView = [UIView new];
        _containerView.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_containerView];

        _topPadConstraint = [_containerView.topAnchor constraintEqualToAnchor:self.topAnchor];
        _bottomPadConstraint = [_containerView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor];
        _leadingPadConstraint = [_containerView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor];
        _trailingPadConstraint = [_containerView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor];
        [NSLayoutConstraint activateConstraints:@[_topPadConstraint, _bottomPadConstraint, _leadingPadConstraint, _trailingPadConstraint]];

        [self buildMaterialChrome];
        [self buildTelegramLiquidLens];
        [self applyCurrentThemeAnimated:NO];
    }
    return self;
}

- (void)buildMaterialChrome {
    _materialStack = [UIStackView new];
    _materialStack.distribution = UIStackViewDistributionFillEqually;
    _materialStack.spacing = 2;
    _materialStack.translatesAutoresizingMaskIntoConstraints = NO;
    [_containerView addSubview:_materialStack];
    _materialStackTop = [_materialStack.topAnchor constraintEqualToAnchor:_containerView.topAnchor constant:5];
    _materialStackLeading = [_materialStack.leadingAnchor constraintEqualToAnchor:_containerView.leadingAnchor constant:5];
    _materialStackTrailing = [_materialStack.trailingAnchor constraintEqualToAnchor:_containerView.trailingAnchor constant:-5];
    _materialStackBottom = [_materialStack.bottomAnchor constraintEqualToAnchor:_containerView.bottomAnchor constant:-5];
    [NSLayoutConstraint activateConstraints:@[_materialStackTop, _materialStackLeading, _materialStackTrailing, _materialStackBottom]];

    NSArray *titles = @[[EWFI18n tr:@"tab_server"], [EWFI18n tr:@"tab_files"], [EWFI18n tr:@"tab_storage"], [EWFI18n tr:@"tab_settings"]];
    NSArray *syms = @[@"wifi", @"folder.fill", @"chart.pie.fill", @"gearshape.fill"];
    _materialItems = [NSMutableArray array];
    for (NSUInteger i = 0; i < 4; i++) {
        EWFCustomTabBarItemView *iv = [[EWFCustomTabBarItemView alloc] initWithTitle:titles[i] symbol:syms[i] index:i];
        [iv addTarget:self action:@selector(materialItemTapped:) forControlEvents:UIControlEventTouchUpInside];
        [[EWFThemeEngine shared] attachSpringPhysicsToControl:iv];
        [_materialItems addObject:iv];
        [_materialStack addArrangedSubview:iv];
    }
}

- (void)buildTelegramLiquidLens {
    // 1. Fondo principal EWFGlassBackgroundView (CABackdropLayer + matriz Telegram + borde Fresnel)
    _glassPanelBg = [EWFGlassBackgroundView new];
    _glassPanelBg.glassStyle = EWFGlassStylePanel;
    _glassPanelBg.interactive = YES;
    _glassPanelBg.pressedScale = 1.025;
    _glassPanelBg.translatesAutoresizingMaskIntoConstraints = NO;
    [_containerView addSubview:_glassPanelBg];
    [NSLayoutConstraint activateConstraints:@[
        [_glassPanelBg.topAnchor constraintEqualToAnchor:_containerView.topAnchor],
        [_glassPanelBg.leadingAnchor constraintEqualToAnchor:_containerView.leadingAnchor],
        [_glassPanelBg.trailingAnchor constraintEqualToAnchor:_containerView.trailingAnchor],
        [_glassPanelBg.bottomAnchor constraintEqualToAnchor:_containerView.bottomAnchor]
    ]];

    // Z-order exacto de abajo arriba dentro de _glassPanelBg.contentView:
    // 1) _restingTintBlob
    _restingTintBlob = [UIImageView new];
    _restingTintBlob.userInteractionEnabled = NO;
    [_glassPanelBg.contentView addSubview:_restingTintBlob];

    // 2) _liftedLensView (debajo de _glassItemsStack para que iconos/texto sean siempre nitidos)
    _liftedLensView = [EWFGlassBackgroundView new];
    _liftedLensView.glassStyle = EWFGlassStyleClear;
    _liftedLensView.alpha = 0.0;
    _liftedLensView.userInteractionEnabled = NO;
    [_glassPanelBg.contentView addSubview:_liftedLensView];

    // 3) _glassItemsStack con AutoLayout directo sobre _glassPanelBg.contentView
    _glassItemsStack = [UIStackView new];
    _glassItemsStack.distribution = UIStackViewDistributionFillEqually;
    _glassItemsStack.spacing = 0;
    _glassItemsStack.userInteractionEnabled = NO;
    _glassItemsStack.translatesAutoresizingMaskIntoConstraints = NO;
    [_glassPanelBg.contentView addSubview:_glassItemsStack];
    [NSLayoutConstraint activateConstraints:@[
        [_glassItemsStack.topAnchor constraintEqualToAnchor:_glassPanelBg.contentView.topAnchor constant:4],
        [_glassItemsStack.bottomAnchor constraintEqualToAnchor:_glassPanelBg.contentView.bottomAnchor constant:-4],
        [_glassItemsStack.leadingAnchor constraintEqualToAnchor:_glassPanelBg.contentView.leadingAnchor constant:4],
        [_glassItemsStack.trailingAnchor constraintEqualToAnchor:_glassPanelBg.contentView.trailingAnchor constant:-4]
    ]];

    NSArray *titles = @[[EWFI18n tr:@"tab_server"], [EWFI18n tr:@"tab_files"], [EWFI18n tr:@"tab_storage"], [EWFI18n tr:@"tab_settings"]];
    NSArray *syms = @[@"wifi", @"folder.fill", @"chart.pie.fill", @"gearshape.fill"];
    _glassItems = [NSMutableArray array];
    for (NSUInteger i = 0; i < 4; i++) {
        EWFCustomTabBarItemView *gv = [[EWFCustomTabBarItemView alloc] initWithTitle:titles[i] symbol:syms[i] index:i];
        gv.userInteractionEnabled = NO;
        gv.fullPillBg.backgroundColor = [UIColor clearColor];
        gv.iconPill.backgroundColor = [UIColor clearColor];
        [_glassItemsStack addArrangedSubview:gv];
        [_glassItems addObject:gv];
    }

    __weak typeof(self) ws = self;
    _glassPanelBg.onLayout = ^(CGSize sz) {
        if (!ws || ![[EWFThemeEngine shared] isLiquidGlass]) return;
        if (sz.width < 40 || sz.height < 20) return;
        ws.glassPanelBg.cornerRadius = sz.height * 0.5;
        if (ws.lensCenterX <= 1.0 && !ws.isLifted) {
            ws.lensCenterX = [ws centerXForTabIndex:ws.selectedIndex];
        }
        [ws updateLensGeometryAnimated:NO];
    };

    UILongPressGestureRecognizer *touch = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(handleLensGesture:)];
    touch.minimumPressDuration = 0.0;
    touch.delegate = self;
    [_glassPanelBg addGestureRecognizer:touch];
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)otherGestureRecognizer {
    return YES;
}

- (CGRect)lensFrameForCenterX:(CGFloat)cx lifted:(BOOL)lifted {
    CGSize sz = _glassPanelBg.bounds.size;
    if (sz.width < 40 || sz.height < 20) return CGRectZero;
    CGFloat itemW = (sz.width - 8.0) / 4.0;
    CGFloat baseW = itemW;
    CGFloat baseH = sz.height - 8.0;
    CGFloat inset = lifted ? -2.0 : 0.0;
    CGFloat w = baseW - inset * 2.0;
    CGFloat h = baseH - inset * 2.0;
    CGFloat minX = 4.0 + w * 0.5;
    CGFloat maxX = sz.width - 4.0 - w * 0.5;
    CGFloat clampedX = MIN(MAX(cx, minX), MAX(minX, maxX));
    return CGRectMake(clampedX - w * 0.5, (sz.height - h) * 0.5, w, h);
}

- (CGFloat)centerXForTabIndex:(NSUInteger)idx {
    CGSize sz = _glassPanelBg.bounds.size;
    CGFloat itemW = (sz.width - 8.0) / 4.0;
    return 4.0 + itemW * (idx + 0.5);
}

- (void)handleLensGesture:(UILongPressGestureRecognizer *)gr {
    if (![[EWFThemeEngine shared] isLiquidGlass]) return;
    CGPoint pt = [gr locationInView:_glassPanelBg];
    CGSize sz = _glassPanelBg.bounds.size;
    if (sz.width < 40) return;

    if (gr.state == UIGestureRecognizerStateBegan) {
        _isLifted = YES;
        _lensCenterX = pt.x;
        [self updateLensGeometryAnimated:YES];
    } else if (gr.state == UIGestureRecognizerStateChanged) {
        _lensCenterX = pt.x;
        [self updateLensGeometryAnimated:NO];
    } else {
        NSInteger targetIdx = (NSInteger)floor(((pt.x - 4.0) / MAX(1.0, sz.width - 8.0)) * 4.0);
        targetIdx = MAX(0, MIN(3, targetIdx));
        _selectedIndex = (NSUInteger)targetIdx;
        _lensCenterX = [self centerXForTabIndex:_selectedIndex];
        [self updateLensGeometryAnimated:YES];
        if (self.onSelectTab) self.onSelectTab(_selectedIndex);

        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(220 * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{
            self->_isLifted = NO;
            [self updateLensGeometryAnimated:YES];
        });
    }
}

- (void)materialItemTapped:(EWFCustomTabBarItemView *)sender {
    self.selectedIndex = sender.index;
    if (self.onSelectTab) self.onSelectTab(sender.index);
}

- (void)setSelectedIndex:(NSUInteger)selectedIndex {
    if (_selectedIndex == selectedIndex) return;
    _selectedIndex = selectedIndex;
    _lensCenterX = [self centerXForTabIndex:selectedIndex];
    [self applyCurrentThemeAnimated:YES];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    [_containerView layoutIfNeeded];
    EWFThemeEngine *t = [EWFThemeEngine shared];
    if ([t isMaterialExpressive]) {
        CGFloat h = _containerView.bounds.size.height;
        if (h > 2.0) {
            _containerView.layer.cornerCurve = kCACornerCurveCircular;
            _containerView.layer.cornerRadius = h * 0.5;
        }
    } else if (![t isLiquidGlass]) {
        _containerView.layer.cornerRadius = 0;
    }

    if (![t isLiquidGlass]) return;
    CGSize sz = _glassPanelBg.bounds.size;
    if (sz.width < 40 || sz.height < 20) return;

    _glassPanelBg.cornerRadius = sz.height * 0.5;
    [_glassPanelBg updateAppearance];
    if (_lensCenterX <= 1.0 && !_isLifted) {
        _lensCenterX = [self centerXForTabIndex:_selectedIndex];
    }
    [self updateLensGeometryAnimated:NO];
}

- (void)updateLensGeometryAnimated:(BOOL)animated {
    CGSize sz = _glassPanelBg.bounds.size;
    if (sz.width < 40 || sz.height < 20) return;
    CGFloat cx = (_lensCenterX > 1.0) ? _lensCenterX : [self centerXForTabIndex:_selectedIndex];
    CGRect lf = [self lensFrameForCenterX:cx lifted:_isLifted];
    EWFThemeEngine *t = [EWFThemeEngine shared];
    BOOL isDark = [t isDarkEffectiveForTraitCollection:self.traitCollection];

    if (!_restingTintBlob.image || fabs(_restingTintBlob.image.size.height - (lf.size.height + 2.0)) > 1.5) {
        _restingTintBlob.image = [[EWFGlassBackgroundView stretchableFilledCircleImageWithDiameter:lf.size.height color:[UIColor whiteColor]]
                                  imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    }

    _restingTintBlob.tintColor = [UIColor colorWithWhite:(isDark ? 1.0 : 0.0) alpha:(isDark ? 0.16 : 0.08)];

    NSUInteger activeIdx = _isLifted
        ? (NSUInteger)MAX(0, MIN(3, (NSInteger)floor(((cx - 4.0) / MAX(1.0, sz.width - 8.0)) * 4.0)))
        : _selectedIndex;

    void (^apply)(void) = ^{
        self->_restingTintBlob.frame = lf;
        self->_restingTintBlob.alpha = self->_isLifted ? 0.0 : 1.0;

        self->_liftedLensView.frame = lf;
        [self->_liftedLensView updateWithCornerRadius:(lf.size.height * 0.5) isDark:isDark style:EWFGlassStyleClear interactive:NO];
        self->_liftedLensView.alpha = self->_isLifted ? 1.0 : 0.0;
        self->_liftedLensView.transform = self->_isLifted ? CGAffineTransformMakeScale(1.05, 1.07) : CGAffineTransformIdentity;

        for (NSUInteger i = 0; i < self->_glassItems.count; i++) {
            EWFCustomTabBarItemView *gv = self->_glassItems[i];
            BOOL act = (i == activeIdx);
            gv.iconView.tintColor = act ? [t primaryColor] : [t onSurfaceColor];
            gv.titleLabel.textColor = act ? [t primaryColor] : [t onSurfaceColor];
            gv.titleLabel.font = act ? [t sectionFontOfSize:10.5] : [t captionFontOfSize:10.5];
            gv.transform = (act && self->_isLifted) ? CGAffineTransformMakeScale(1.06, 1.06) : CGAffineTransformIdentity;
        }
    };

    if (animated) {
        [UIView animateWithDuration:0.30 delay:0 usingSpringWithDamping:0.78 initialSpringVelocity:0.4 options:(UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState) animations:apply completion:nil];
    } else {
        apply();
    }
}

- (void)applyCurrentThemeAnimated:(BOOL)animated {
    EWFThemeEngine *t = [EWFThemeEngine shared];
    BOOL show = [t usesCustomBottomBar];
    self.hidden = !show;
    if (!show) return;

    BOOL isGlass = [t isLiquidGlass];
    BOOL isExpressive = [t isMaterialExpressive];
    BOOL isDark = [t isDarkEffectiveForTraitCollection:self.traitCollection];

    _glassPanelBg.hidden = !isGlass;
    _materialStack.hidden = isGlass;

    if (isGlass) {
        _topPadConstraint.constant = 4;
        _bottomPadConstraint.constant = -4;
        _leadingPadConstraint.constant = 16;
        _trailingPadConstraint.constant = -16;
        _containerView.backgroundColor = [UIColor clearColor];
        _containerView.layer.borderWidth = 0;
        _containerView.layer.shadowOpacity = 0;

        [_glassPanelBg updateAppearance];
        [self updateLensGeometryAnimated:animated];
        [self setNeedsLayout];
        return;
    }

    if (isExpressive) {
        _topPadConstraint.constant = 4;
        _bottomPadConstraint.constant = -4;
        _leadingPadConstraint.constant = 12;
        _trailingPadConstraint.constant = -12;
        _materialStackTop.constant = 5;
        _materialStackBottom.constant = -5;
        _materialStackLeading.constant = 5;
        _materialStackTrailing.constant = -5;
        _materialStack.spacing = 2;
        _containerView.backgroundColor = [t surfaceContainerHighestColor];
        _containerView.layer.cornerCurve = kCACornerCurveCircular;
        _containerView.layer.borderWidth = 1.0;
        _containerView.layer.borderColor = [[t outlineVariantColor] colorWithAlphaComponent:0.45].CGColor;
        _containerView.layer.shadowColor = [UIColor blackColor].CGColor;
        _containerView.layer.shadowOpacity = isDark ? 0.40 : 0.16;
        _containerView.layer.shadowOffset = CGSizeMake(0, 8);
        _containerView.layer.shadowRadius = 16;
    } else {
        _topPadConstraint.constant = 0;
        _bottomPadConstraint.constant = 0;
        _leadingPadConstraint.constant = 0;
        _trailingPadConstraint.constant = 0;
        _materialStackTop.constant = 6;
        _materialStackBottom.constant = -6;
        _materialStackLeading.constant = 6;
        _materialStackTrailing.constant = -6;
        _materialStack.spacing = 4;
        _containerView.backgroundColor = [t surfaceContainerColor];
        _containerView.layer.cornerRadius = 0;
        _containerView.layer.borderWidth = 0.5;
        _containerView.layer.borderColor = [[t outlineVariantColor] colorWithAlphaComponent:0.55].CGColor;
        _containerView.layer.shadowOpacity = 0;
    }

    void (^applyItems)(void) = ^{
        for (NSUInteger i = 0; i < self->_materialItems.count; i++) {
            EWFCustomTabBarItemView *iv = self->_materialItems[i];
            BOOL active = (i == self->_selectedIndex);
            iv.fullPillBg.backgroundColor = [UIColor clearColor];
            iv.iconPill.backgroundColor = [UIColor clearColor];
            if (isExpressive) {
                iv.fullPillBg.backgroundColor = active ? [t primaryContainerColor] : [UIColor clearColor];
                [iv setNeedsLayout];
                UIColor *fg = active ? [t onPrimaryContainerColor] : [t onSurfaceVariantColor];
                iv.iconView.tintColor = fg;
                iv.titleLabel.textColor = fg;
                iv.titleLabel.font = active ? [t sectionFontOfSize:10.5] : [t bodyFontOfSize:10.5];
            } else {
                iv.iconPill.backgroundColor = active ? [t secondaryContainerColor] : [UIColor clearColor];
                [iv setNeedsLayout];
                iv.iconView.tintColor = active ? [t onSecondaryContainerColor] : [t onSurfaceVariantColor];
                iv.titleLabel.textColor = active ? [t onSurfaceColor] : [t onSurfaceVariantColor];
                iv.titleLabel.font = active ? [t sectionFontOfSize:11] : [t bodyFontOfSize:11];
            }
        }
    };
    if (animated) {
        [UIView animateWithDuration:0.32 delay:0 usingSpringWithDamping:0.74 initialSpringVelocity:0.6 options:0 animations:applyItems completion:nil];
    } else {
        applyItems();
    }
    [self setNeedsLayout];
}

@end

#pragma mark - Material You Editorial Header View

@interface EWFMaterialHeaderView ()
@property (nonatomic, strong) UIView *badgeBox;
@property (nonatomic, strong) UIImageView *badgeIcon;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *subtitleLabel;
@property (nonatomic, strong) UIControl *statusPill;
@property (nonatomic, strong) UIView *dotView;
@property (nonatomic, strong) UILabel *statusLabel;
@end

@implementation EWFMaterialHeaderView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _badgeBox = [UIView new];
        _badgeBox.layer.cornerRadius = 16.0;
        _badgeBox.translatesAutoresizingMaskIntoConstraints = NO;

        _badgeIcon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"arrow.up.arrow.down.circle.fill"]];
        _badgeIcon.contentMode = UIViewContentModeScaleAspectFit;
        _badgeIcon.translatesAutoresizingMaskIntoConstraints = NO;
        [_badgeBox addSubview:_badgeIcon];

        _titleLabel = [UILabel new];
        _titleLabel.text = @"Expressive Web Files";

        _subtitleLabel = [UILabel new];
        _subtitleLabel.text = [NSString stringWithFormat:@"iOS · %@", [EWFI18n tr:@"vol_photos"]];

        UIStackView *tCol = [[UIStackView alloc] initWithArrangedSubviews:@[_titleLabel, _subtitleLabel]];
        tCol.axis = UILayoutConstraintAxisVertical;
        tCol.spacing = 1;

        _statusPill = [UIControl new];
        _statusPill.layer.cornerRadius = 18.0;
        [_statusPill addTarget:self action:@selector(statusTapped) forControlEvents:UIControlEventTouchUpInside];
        [[EWFThemeEngine shared] attachSpringPhysicsToControl:_statusPill];
        _statusPill.translatesAutoresizingMaskIntoConstraints = NO;

        _dotView = [UIView new];
        _dotView.layer.cornerRadius = 4.5;
        _dotView.userInteractionEnabled = NO;
        _dotView.translatesAutoresizingMaskIntoConstraints = NO;

        _statusLabel = [UILabel new];
        _statusLabel.userInteractionEnabled = NO;

        UIStackView *ps = [[UIStackView alloc] initWithArrangedSubviews:@[_dotView, _statusLabel]];
        ps.spacing = 6;
        ps.alignment = UIStackViewAlignmentCenter;
        ps.userInteractionEnabled = NO;
        ps.translatesAutoresizingMaskIntoConstraints = NO;
        [_statusPill addSubview:ps];

        UIStackView *root = [[UIStackView alloc] initWithArrangedSubviews:@[_badgeBox, tCol, _statusPill]];
        root.spacing = 12;
        root.alignment = UIStackViewAlignmentCenter;
        root.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:root];

        [NSLayoutConstraint activateConstraints:@[
            [_badgeBox.widthAnchor constraintEqualToConstant:46],
            [_badgeBox.heightAnchor constraintEqualToConstant:46],
            [_badgeIcon.centerXAnchor constraintEqualToAnchor:_badgeBox.centerXAnchor],
            [_badgeIcon.centerYAnchor constraintEqualToAnchor:_badgeBox.centerYAnchor],
            [_badgeIcon.widthAnchor constraintEqualToConstant:24],
            [_badgeIcon.heightAnchor constraintEqualToConstant:24],

            [_dotView.widthAnchor constraintEqualToConstant:9],
            [_dotView.heightAnchor constraintEqualToConstant:9],
            [ps.topAnchor constraintEqualToAnchor:_statusPill.topAnchor constant:8],
            [ps.bottomAnchor constraintEqualToAnchor:_statusPill.bottomAnchor constant:-8],
            [ps.leadingAnchor constraintEqualToAnchor:_statusPill.leadingAnchor constant:12],
            [ps.trailingAnchor constraintEqualToAnchor:_statusPill.trailingAnchor constant:-12],

            [root.topAnchor constraintEqualToAnchor:self.topAnchor constant:4],
            [root.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-4],
            [root.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
            [root.trailingAnchor constraintEqualToAnchor:self.trailingAnchor]
        ]];
        [self refreshThemeAndStatus];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    if (_statusPill.bounds.size.height > 2.0) {
        _statusPill.layer.cornerCurve = kCACornerCurveCircular;
        _statusPill.layer.cornerRadius = _statusPill.bounds.size.height * 0.5;
    }
}

- (void)statusTapped { if (self.onToggleServer) self.onToggleServer(); }

- (void)refreshThemeAndStatus {
    EWFThemeEngine *t = [EWFThemeEngine shared];
    BOOL on = [EWFStats shared].serverRunning;

    _badgeBox.backgroundColor = [t primaryContainerColor];
    _badgeBox.layer.cornerRadius = [EWFThemeEngine concentricRadiusForOuter:[t cardCornerRadius] padding:10.0];
    _badgeIcon.tintColor = [t onPrimaryContainerColor];

    _titleLabel.font = [t editorialTitleFontOfSize:20];
    _titleLabel.textColor = [t onSurfaceColor];
    _subtitleLabel.font = [t captionFontOfSize:12];
    _subtitleLabel.textColor = [t onSurfaceVariantColor];

    _statusPill.backgroundColor = on ? [t primaryContainerColor] : [t surfaceContainerHighColor];
    _dotView.backgroundColor = on ? [UIColor systemGreenColor] : [UIColor systemRedColor];
    _statusLabel.text = on ? @"ON" : @"OFF";
    _statusLabel.font = [t sectionFontOfSize:12];
    _statusLabel.textColor = on ? [t onPrimaryContainerColor] : [t onSurfaceVariantColor];
}

@end

#pragma mark - Apple HIG Scroll Edge Effect

@interface EWFGlassScrollEdgeView ()
@property (nonatomic, strong) CAGradientLayer *grad;
@end

@implementation EWFGlassScrollEdgeView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.userInteractionEnabled = NO;
        _grad = [CAGradientLayer layer];
        [self.layer addSublayer:_grad];
        [self applyCurrentTheme];
    }
    return self;
}

- (void)layoutSubviews { [super layoutSubviews]; _grad.frame = self.bounds; }

- (void)applyCurrentTheme {
    EWFThemeEngine *t = [EWFThemeEngine shared];
    self.hidden = ![t isLiquidGlass];
    if (self.hidden) return;
    UIColor *bg = [[t surfaceColor] resolvedColorWithTraitCollection:self.traitCollection];
    _grad.colors = @[
        (id)[bg colorWithAlphaComponent:0.86].CGColor,
        (id)[bg colorWithAlphaComponent:0.42].CGColor,
        (id)[bg colorWithAlphaComponent:0.0].CGColor
    ];
    _grad.locations = @[@0.0, @0.55, @1.0];
}

@end
