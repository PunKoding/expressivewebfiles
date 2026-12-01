#import "EWFCustomNavChrome.h"
#import "EWFThemeEngine.h"
#import "EWFRaytracedGlassView.h"
#import "EWFI18n.h"
#import "EWFStats.h"
#import <QuartzCore/QuartzCore.h>

#pragma mark - Custom Floating / Docked Tab Bar (Liquid Glass + Material You + Material 3 Expressive)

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
        _fullPillBg.layer.cornerRadius = 26.0;
        _fullPillBg.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_fullPillBg];

        _iconPill = [UIView new];
        _iconPill.userInteractionEnabled = NO;
        _iconPill.layer.cornerRadius = 14.0;
        _iconPill.translatesAutoresizingMaskIntoConstraints = NO;

        UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:17 weight:UIImageSymbolWeightSemibold];
        _iconView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:sym withConfiguration:cfg]];
        _iconView.contentMode = UIViewContentModeScaleAspectFit;
        _iconView.translatesAutoresizingMaskIntoConstraints = NO;
        [_iconPill addSubview:_iconView];

        _titleLabel = [UILabel new];
        _titleLabel.text = title;
        _titleLabel.textAlignment = NSTextAlignmentCenter;
        _titleLabel.adjustsFontSizeToFitWidth = YES;
        _titleLabel.minimumScaleFactor = 0.72;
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
            [st.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:2],
            [st.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-2]
        ]];
    }
    return self;
}

@end

@interface EWFCustomTabBarView ()
@property (nonatomic, strong) UIView *containerView;
@property (nonatomic, strong) EWFRaytracedGlassView *glassBg;
@property (nonatomic, strong) UIView *liquidLensView;
@property (nonatomic, strong) UIStackView *itemsStack;
@property (nonatomic, strong) NSMutableArray<EWFCustomTabBarItemView *> *itemViews;
@property (nonatomic, strong) NSLayoutConstraint *topPadConstraint;
@property (nonatomic, strong) NSLayoutConstraint *bottomPadConstraint;
@property (nonatomic, strong) NSLayoutConstraint *leadingPadConstraint;
@property (nonatomic, strong) NSLayoutConstraint *trailingPadConstraint;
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

        _glassBg = [EWFRaytracedGlassView new];
        _glassBg.glassCornerRadius = 31.0;
        _glassBg.translatesAutoresizingMaskIntoConstraints = NO;
        [_containerView addSubview:_glassBg];

        _liquidLensView = [UIView new];
        _liquidLensView.userInteractionEnabled = NO;
        _liquidLensView.layer.cornerRadius = 26.0;
        _liquidLensView.hidden = YES;
        [_containerView addSubview:_liquidLensView];

        _itemsStack = [UIStackView new];
        _itemsStack.distribution = UIStackViewDistributionFillEqually;
        _itemsStack.spacing = 4;
        _itemsStack.translatesAutoresizingMaskIntoConstraints = NO;
        [_containerView addSubview:_itemsStack];

        NSArray *titles = @[[EWFI18n tr:@"tab_server"], [EWFI18n tr:@"tab_files"], [EWFI18n tr:@"tab_storage"], [EWFI18n tr:@"tab_settings"]];
        NSArray *syms = @[@"wifi", @"folder.fill", @"chart.pie.fill", @"gearshape.fill"];
        _itemViews = [NSMutableArray array];
        for (NSUInteger i = 0; i < 4; i++) {
            EWFCustomTabBarItemView *iv = [[EWFCustomTabBarItemView alloc] initWithTitle:titles[i] symbol:syms[i] index:i];
            [iv addTarget:self action:@selector(itemTapped:) forControlEvents:UIControlEventTouchUpInside];
            [[EWFThemeEngine shared] attachSpringPhysicsToControl:iv];
            [_itemViews addObject:iv];
            [_itemsStack addArrangedSubview:iv];
        }

        _topPadConstraint = [_containerView.topAnchor constraintEqualToAnchor:self.topAnchor];
        _bottomPadConstraint = [_containerView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor];
        _leadingPadConstraint = [_containerView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor];
        _trailingPadConstraint = [_containerView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor];

        [NSLayoutConstraint activateConstraints:@[
            _topPadConstraint, _bottomPadConstraint, _leadingPadConstraint, _trailingPadConstraint,
            [_glassBg.topAnchor constraintEqualToAnchor:_containerView.topAnchor],
            [_glassBg.leadingAnchor constraintEqualToAnchor:_containerView.leadingAnchor],
            [_glassBg.trailingAnchor constraintEqualToAnchor:_containerView.trailingAnchor],
            [_glassBg.bottomAnchor constraintEqualToAnchor:_containerView.bottomAnchor],
            [_itemsStack.topAnchor constraintEqualToAnchor:_containerView.topAnchor constant:6],
            [_itemsStack.leadingAnchor constraintEqualToAnchor:_containerView.leadingAnchor constant:6],
            [_itemsStack.trailingAnchor constraintEqualToAnchor:_containerView.trailingAnchor constant:-6],
            [_itemsStack.bottomAnchor constraintEqualToAnchor:_containerView.bottomAnchor constant:-6]
        ]];

        [self applyCurrentThemeAnimated:NO];
    }
    return self;
}

- (void)setGlassBackdropSource:(UIView *)glassBackdropSource {
    _glassBackdropSource = glassBackdropSource;
    _glassBg.backdropSourceView = glassBackdropSource;
}

- (void)invalidateGlassBackdrop {
    [_glassBg invalidateBackdropNow];
}

- (void)setSelectedIndex:(NSUInteger)selectedIndex {
    if (_selectedIndex == selectedIndex) return;
    _selectedIndex = selectedIndex;
    [self applyCurrentThemeAnimated:YES];
}

- (void)itemTapped:(EWFCustomTabBarItemView *)sender {
    [_glassBg pulseInteractionHighlight];
    self.selectedIndex = sender.index;
    if (self.onSelectTab) self.onSelectTab(sender.index);
}

- (void)layoutSubviews {
    [super layoutSubviews];
    if (!_liquidLensView.hidden && _selectedIndex < _itemViews.count) {
        UIView *target = _itemViews[_selectedIndex];
        CGRect f = [_containerView convertRect:CGRectInset(target.frame, 0, -1) fromView:_itemsStack];
        if (f.size.width > 10) {
            _liquidLensView.frame = f;
            _liquidLensView.layer.cornerRadius = f.size.height / 2.0;
        }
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

    _glassBg.hidden = !isGlass;
    _liquidLensView.hidden = !isGlass;

    if (isGlass) {
        // Apple HIG Liquid Glass Floating Pill Bar
        _topPadConstraint.constant = 4;
        _bottomPadConstraint.constant = -6;
        _leadingPadConstraint.constant = 16;
        _trailingPadConstraint.constant = -16;
        _containerView.backgroundColor = [UIColor clearColor];
        _containerView.layer.cornerRadius = 31.0;
        _containerView.layer.borderWidth = 0;
        _containerView.layer.shadowColor = [UIColor blackColor].CGColor;
        _containerView.layer.shadowOpacity = isDark ? 0.35 : 0.14;
        _containerView.layer.shadowOffset = CGSizeMake(0, 8);
        _containerView.layer.shadowRadius = 18;
        _glassBg.glassCornerRadius = 31.0;

        _liquidLensView.backgroundColor = isDark
            ? [UIColor colorWithWhite:1.0 alpha:0.16]
            : [UIColor colorWithWhite:1.0 alpha:0.65];
        _liquidLensView.layer.borderWidth = 0.8;
        _liquidLensView.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:isDark ? 0.25 : 0.85].CGColor;
    } else if (isExpressive) {
        // Android Material 3 Expressive Floating Capsule
        _topPadConstraint.constant = 4;
        _bottomPadConstraint.constant = -6;
        _leadingPadConstraint.constant = 14;
        _trailingPadConstraint.constant = -14;
        _containerView.backgroundColor = [t surfaceContainerHighestColor];
        _containerView.layer.cornerRadius = 34.0;
        _containerView.layer.borderWidth = 1.0;
        _containerView.layer.borderColor = [[t outlineVariantColor] colorWithAlphaComponent:0.45].CGColor;
        _containerView.layer.shadowColor = [UIColor blackColor].CGColor;
        _containerView.layer.shadowOpacity = isDark ? 0.40 : 0.16;
        _containerView.layer.shadowOffset = CGSizeMake(0, 8);
        _containerView.layer.shadowRadius = 16;
    } else {
        // Android Material You Docked Bar + M3_ICON_PILL
        _topPadConstraint.constant = 0;
        _bottomPadConstraint.constant = 0;
        _leadingPadConstraint.constant = 0;
        _trailingPadConstraint.constant = 0;
        _containerView.backgroundColor = [t surfaceContainerColor];
        _containerView.layer.cornerRadius = 0;
        _containerView.layer.borderWidth = 0.5;
        _containerView.layer.borderColor = [[t outlineVariantColor] colorWithAlphaComponent:0.55].CGColor;
        _containerView.layer.shadowOpacity = 0;
    }

    void (^applyItems)(void) = ^{
        for (NSUInteger i = 0; i < self->_itemViews.count; i++) {
            EWFCustomTabBarItemView *iv = self->_itemViews[i];
            BOOL active = (i == self->_selectedIndex);
            iv.fullPillBg.backgroundColor = [UIColor clearColor];
            iv.iconPill.backgroundColor = [UIColor clearColor];

            if (isGlass) {
                UIColor *fg = active ? [t primaryColor] : [t onSurfaceVariantColor];
                iv.iconView.tintColor = fg;
                iv.titleLabel.textColor = fg;
                iv.titleLabel.font = active ? [t sectionFontOfSize:10.5] : [t captionFontOfSize:10.5];
                if (active && self->_itemsStack.bounds.size.width > 10) {
                    CGRect f = [self->_containerView convertRect:CGRectInset(iv.frame, 0, -1) fromView:self->_itemsStack];
                    self->_liquidLensView.frame = f;
                    self->_liquidLensView.layer.cornerRadius = f.size.height / 2.0;
                }
            } else if (isExpressive) {
                iv.fullPillBg.backgroundColor = active ? [t primaryContainerColor] : [UIColor clearColor];
                iv.fullPillBg.layer.cornerRadius = 26.0;
                UIColor *fg = active ? [t onPrimaryContainerColor] : [t onSurfaceVariantColor];
                iv.iconView.tintColor = fg;
                iv.titleLabel.textColor = fg;
                iv.titleLabel.font = active ? [t sectionFontOfSize:11] : [t bodyFontOfSize:11];
            } else {
                iv.iconPill.backgroundColor = active ? [t secondaryContainerColor] : [UIColor clearColor];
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

#pragma mark - Material You Editorial Header View (Identico a Android OsSkinRenderer)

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

- (void)statusTapped {
    if (self.onToggleServer) self.onToggleServer();
}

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

- (void)layoutSubviews {
    [super layoutSubviews];
    _grad.frame = self.bounds;
}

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
