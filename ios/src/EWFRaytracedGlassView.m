#import "EWFRaytracedGlassView.h"
#import "EWFThemeEngine.h"
#import <QuartzCore/QuartzCore.h>

#pragma mark - Private CoreAnimation Helpers (Telegram UIKitUtils.m / LegacyGlassView.swift parity)

@interface EWFNullActionDelegate : NSObject <CALayerDelegate>
@end
@implementation EWFNullActionDelegate
- (id<CAAction>)actionForLayer:(CALayer *)layer forKey:(NSString *)event {
    return (id<CAAction>)[NSNull null];
}
@end

NSObject *_Nullable EWFMakeCAFilter(NSString *name) {
    Class cls = NSClassFromString(@"CAFilter");
    SEL sel = NSSelectorFromString(@"filterWithName:");
    if (!cls || ![cls respondsToSelector:sel]) return nil;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
    return [cls performSelector:sel withObject:name];
#pragma clang diagnostic pop
}

CALayer *_Nullable EWFCreateBackdropLayer(void) {
    NSString *clsName = [@[@"CA", @"Backdrop", @"Layer"] componentsJoinedByString:@""];
    Class cls = NSClassFromString(clsName);
    if (!cls) return nil;
    id layer = [[cls alloc] init];
    return [layer isKindOfClass:[CALayer class]] ? (CALayer *)layer : nil;
}

NSValue *EWFCAColorMatrixValue(const float *matrix) {
    return [NSValue valueWithBytes:matrix objCType:"{CAColorMatrix=ffffffffffffffffffff}"];
}

#pragma mark - TouchEffect + GlassHighlightGestureRecognizer (Telegram TouchEffect.swift parity)

static CGFloat EWFBezierPoint(CGFloat c1x, CGFloat c2x, CGFloat t) {
    CGFloat u = 1.0 - t;
    return 3.0 * u * u * t * c1x + 3.0 * u * t * t * c2x + t * t * t;
}

@interface EWFGlassTouchEffect : NSObject
@property (nonatomic, weak) UIView *targetView;
@property (nonatomic, weak) UIView *highlightContainerView;
@property (nonatomic, strong) CAGradientLayer *radialHighlightLayer;
@property (nonatomic, assign) BOOL isTracking;
@property (nonatomic, assign) BOOL appliedTracking;
@property (nonatomic, assign) CGPoint stretchVector;
@property (nonatomic, assign) CGPoint touchLocation;
@property (nonatomic, assign) BOOL hasTouchLocation;
@property (nonatomic, assign) CGFloat pressedScale;
@end

@implementation EWFGlassTouchEffect

- (instancetype)initWithView:(UIView *)view highlightContainer:(nullable UIView *)container {
    self = [super init];
    if (self) {
        _targetView = view;
        _highlightContainerView = container;

        _radialHighlightLayer = [CAGradientLayer layer];
        _radialHighlightLayer.type = kCAGradientLayerRadial;
        NSMutableArray *cols = [NSMutableArray array];
        NSMutableArray *locs = [NSMutableArray array];
        const int numSteps = 8;
        for (int i = 0; i < numSteps; i++) {
            if (i == 0) {
                [cols addObject:(id)[UIColor whiteColor].CGColor];
                [locs addObject:@0.0];
            } else {
                CGFloat step = (CGFloat)(i - 1) / (CGFloat)(numSteps - 2);
                CGFloat alpha = 0.5 * (1.0 - EWFBezierPoint(0.42, 0.58, step));
                [cols addObject:(id)[UIColor colorWithWhite:1.0 alpha:alpha].CGColor];
                [locs addObject:@(0.5 + 0.5 * step)];
            }
        }
        _radialHighlightLayer.colors = cols;
        _radialHighlightLayer.locations = locs;
        _radialHighlightLayer.startPoint = CGPointMake(0.5, 0.5);
        _radialHighlightLayer.endPoint = CGPointMake(1.0, 1.0);
        _radialHighlightLayer.opacity = 0.0;
        _radialHighlightLayer.actions = @{
            @"position": [NSNull null],
            @"bounds": [NSNull null],
            @"opacity": [NSNull null]
        };
        if (container) {
            [container.layer addSublayer:_radialHighlightLayer];
        }
    }
    return self;
}

- (void)dealloc {
    [_radialHighlightLayer removeFromSuperlayer];
}

- (CATransform3D)currentTransform {
    UIView *ref = _highlightContainerView ?: _targetView;
    CGFloat viewWidth = MAX(1.0, ref.bounds.size.width);
    CGFloat viewHeight = MAX(1.0, ref.bounds.size.height);
    CGFloat aspectRatio = viewWidth / viewHeight;

    CGFloat baseScaleX = 1.0, baseScaleY = 1.0;
    if (_isTracking) {
        if (_pressedScale > 0.01) {
            baseScaleX = _pressedScale;
            baseScaleY = _pressedScale;
        } else if (viewWidth < viewHeight) {
            baseScaleY = 1.0 + 20.0 / viewHeight;
            baseScaleX = baseScaleY;
        } else {
            baseScaleX = 1.0 + 20.0 / viewWidth;
            baseScaleY = baseScaleX;
        }
    }
    if (!_isTracking) {
        return CATransform3DScale(CATransform3DIdentity, baseScaleX, baseScaleY, 1.0);
    }

    CGFloat adjustedX = _stretchVector.x / MAX(0.01, aspectRatio);
    CGFloat length = hypot(adjustedX, _stretchVector.y);
    if (length <= 0.001) {
        return CATransform3DScale(CATransform3DIdentity, baseScaleX, baseScaleY, 1.0);
    }

    CGFloat nx = adjustedX / length;
    CGFloat ny = _stretchVector.y / length;
    CGFloat k = -1.0 / ((length / viewHeight) / (5.0 * aspectRatio) + 1.0) + 1.0;
    CGFloat additionalMaxScale = (viewHeight + 16.0 / aspectRatio) / viewHeight - 1.0;
    CGFloat t = additionalMaxScale * k * aspectRatio;
    CGFloat maxOffset = 24.0;

    CATransform3D tr = CATransform3DIdentity;
    if (fabs(nx) > fabs(ny)) {
        CGFloat diff = fabs(nx) - fabs(ny);
        tr.m11 = baseScaleX * (1.0 + t * diff);
        tr.m22 = baseScaleY * (1.0 / (1.0 + t * diff));
    } else {
        CGFloat diff = fabs(ny) - fabs(nx);
        tr.m11 = baseScaleX * (1.0 / (1.0 + t * diff));
        tr.m22 = baseScaleY * (1.0 + t * diff);
    }
    tr.m41 = nx * maxOffset * k;
    tr.m42 = ny * maxOffset * k;
    return tr;
}

- (void)updateHighlightAnimated:(BOOL)animated {
    if (!_highlightContainerView) return;
    float targetOp = _isTracking ? 0.14f : 0.0f;
    if (_hasTouchLocation) {
        _radialHighlightLayer.bounds = CGRectMake(0, 0, 300.0, 300.0);
        _radialHighlightLayer.position = _touchLocation;
    }
    if (animated) {
        CABasicAnimation *anim = [CABasicAnimation animationWithKeyPath:@"opacity"];
        anim.fromValue = @(_radialHighlightLayer.presentationLayer ? _radialHighlightLayer.presentationLayer.opacity : _radialHighlightLayer.opacity);
        _radialHighlightLayer.opacity = targetOp;
        anim.toValue = @(targetOp);
        anim.duration = _isTracking ? 0.12 : 0.22;
        anim.timingFunction = [CAMediaTimingFunction functionWithName:(_isTracking ? kCAMediaTimingFunctionEaseOut : kCAMediaTimingFunctionEaseInEaseOut)];
        [_radialHighlightLayer addAnimation:anim forKey:@"opacity"];
    } else {
        _radialHighlightLayer.opacity = targetOp;
    }
}

- (void)applyTransformAnimated:(BOOL)animated {
    UIView *v = _targetView;
    if (!v) return;
    CATransform3D target = [self currentTransform];
    if (!animated) {
        [v.layer removeAnimationForKey:@"sublayerTransform"];
        v.layer.sublayerTransform = target;
        [self updateHighlightAnimated:NO];
        _appliedTracking = _isTracking;
        return;
    }

    CASpringAnimation *anim = [CASpringAnimation animationWithKeyPath:@"sublayerTransform"];
    CALayer *pres = v.layer.presentationLayer;
    anim.fromValue = [NSValue valueWithCATransform3D:(pres ? pres.sublayerTransform : v.layer.sublayerTransform)];
    anim.toValue = [NSValue valueWithCATransform3D:target];
    if (!_appliedTracking && _isTracking) {
        anim.mass = 1.36;
        anim.stiffness = 568.0;
        anim.damping = 39.7;
    } else {
        anim.mass = 2.0;
        anim.stiffness = 460.0;
        anim.damping = 21.8;
    }
    anim.initialVelocity = 0.0;
    anim.duration = anim.settlingDuration;
    anim.fillMode = kCAFillModeBoth;
    anim.removedOnCompletion = NO;
    v.layer.sublayerTransform = target;
    [v.layer addAnimation:anim forKey:@"sublayerTransform"];
    [self updateHighlightAnimated:YES];
    _appliedTracking = _isTracking;
}

@end

@interface EWFGlassHighlightGestureRecognizer () {
    EWFGlassTouchEffect *_effect;
    CGPoint _initialTouch;
}
@end

@implementation EWFGlassHighlightGestureRecognizer

- (instancetype)initWithTarget:(nullable id)target action:(nullable SEL)action {
    self = [super initWithTarget:target action:action];
    if (self) {
        self.delegate = self;
        self.cancelsTouchesInView = NO;
        self.delaysTouchesBegan = NO;
        self.delaysTouchesEnded = NO;
        self.requiresExclusiveTouchType = NO;
    }
    return self;
}

- (BOOL)canPreventGestureRecognizer:(UIGestureRecognizer *)prevented { return NO; }
- (BOOL)canBePreventedByGestureRecognizer:(UIGestureRecognizer *)preventing { return NO; }
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gr shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)other { return YES; }

- (void)reset {
    if (_effect) {
        _effect.isTracking = NO;
        [_effect applyTransformAnimated:YES];
        _effect = nil;
    }
}

- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    UIView *v = _touchEffectView ?: self.view;
    UITouch *touch = touches.anyObject;
    if (!v || !touch) return;
    _initialTouch = [touch locationInView:v];
    _effect = [[EWFGlassTouchEffect alloc] initWithView:v highlightContainer:_highlightContainerView];
    _effect.pressedScale = _pressedScale;
    if (_highlightContainerView) {
        _effect.touchLocation = [touch locationInView:_highlightContainerView];
        _effect.hasTouchLocation = YES;
    }
    _effect.stretchVector = CGPointZero;
    _effect.isTracking = YES;
    [_effect applyTransformAnimated:YES];
}

- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    UIView *v = _touchEffectView ?: self.view;
    UITouch *touch = touches.anyObject;
    if (!_effect || !v || !touch) return;
    CGPoint loc = [touch locationInView:v];
    if (_highlightContainerView) {
        _effect.touchLocation = [touch locationInView:_highlightContainerView];
        _effect.hasTouchLocation = YES;
    }
    _effect.stretchVector = CGPointMake(loc.x - _initialTouch.x, loc.y - _initialTouch.y);
    [_effect applyTransformAnimated:NO];
}

- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (_effect) {
        _effect.isTracking = NO;
        _effect.stretchVector = CGPointZero;
        [_effect applyTransformAnimated:YES];
        _effect = nil;
    }
}

- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [self touchesEnded:touches withEvent:event];
}

@end

#pragma mark - EWFLegacyGlassView (Telegram LegacyGlassView.swift parity)

@interface EWFLegacyGlassView () {
    CALayer *_backdropLayer;
    EWFNullActionDelegate *_backdropDelegate;
    UIVisualEffectView *_fallbackBlur;
    CGSize _lastSize;
    CGFloat _lastRadius;
    BOOL _lastClear;
    BOOL _hasApplied;
}
@end

@implementation EWFLegacyGlassView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.userInteractionEnabled = NO;
        self.layer.cornerCurve = kCACornerCurveCircular;
        self.clipsToBounds = YES;

        _backdropDelegate = [EWFNullActionDelegate new];
        _backdropLayer = EWFCreateBackdropLayer();
        if (_backdropLayer) {
            _backdropLayer.delegate = _backdropDelegate;
            [_backdropLayer setValue:@1.0 forKey:@"scale"];
            _backdropLayer.rasterizationScale = 1.0;
            [self.layer addSublayer:_backdropLayer];
        } else {
            _fallbackBlur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemChromeMaterial]];
            [self addSubview:_fallbackBlur];
        }
    }
    return self;
}

- (void)updateWithSize:(CGSize)size cornerRadius:(CGFloat)cornerRadius clearStyle:(BOOL)clearStyle {
    CGFloat clampedR = MIN(cornerRadius, MIN(size.width, size.height) * 0.5);
    self.layer.cornerRadius = MAX(0.0, clampedR);

    if (_fallbackBlur) {
        _fallbackBlur.frame = CGRectMake(0, 0, size.width, size.height);
        return;
    }
    if (!_backdropLayer) return;

    _backdropLayer.frame = CGRectMake(0, 0, size.width, size.height);
    if (_hasApplied && _lastClear == clearStyle) return;
    _hasApplied = YES;
    _lastSize = size;
    _lastRadius = cornerRadius;
    _lastClear = clearStyle;

    NSObject *blur = EWFMakeCAFilter(@"gaussianBlur");
    NSObject *cm = EWFMakeCAFilter(@"colorMatrix");
    if (blur && cm) {
        if (clearStyle) {
            NSNumber *rad = @1.5;
            [blur setValue:rad forKey:@"inputRadius"];
            _backdropLayer.filters = @[blur];
        } else {
            [blur setValue:@2.0 forKey:@"inputRadius"];
            // Matriz exacta 20-float de Telegram-iOS LegacyGlassView.swift
            static const float mat[20] = {
                2.6705f, -1.1088f, -0.1117f, 0.0f, 0.05f,
               -0.3295f,  1.8914f, -0.1119f, 0.0f, 0.05f,
               -0.3297f, -1.1084f,  2.8881f, 0.0f, 0.05f,
                0.0f,     0.0f,     0.0f,    1.0f, 0.0f
            };
            [cm setValue:EWFCAColorMatrixValue(mat) forKey:@"inputColorMatrix"];
            [cm setValue:@YES forKey:@"inputBackdropAware"];
            _backdropLayer.filters = @[cm, blur];
        }
    }
}

@end

#pragma mark - EWFGlassBackgroundView (Telegram GlassBackgroundComponent.swift parity)

@interface EWFGlassBackgroundView () {
    UIImageView *_shadowView;
    EWFLegacyGlassView *_legacyView;
    UIImageView *_foregroundView;
    UIView *_highlightContainerView;
    EWFGlassHighlightGestureRecognizer *_highlightRecognizer;
    CGSize _lastLayoutSize;
    BOOL _lastDark;
    EWFGlassStyle _lastStyle;
    CGFloat _lastCornerR;
}
@end

@implementation EWFGlassBackgroundView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _glassStyle = EWFGlassStylePanel;
        _cornerRadius = 24.0;
        _interactive = NO;
        _lastDark = NO;
        _lastStyle = (EWFGlassStyle)-1;
        _lastCornerR = -1;

        _shadowView = [UIImageView new];
        _shadowView.userInteractionEnabled = NO;
        [self addSubview:_shadowView];

        _legacyView = [EWFLegacyGlassView new];
        [self addSubview:_legacyView];

        _foregroundView = [UIImageView new];
        _foregroundView.userInteractionEnabled = NO;
        [self addSubview:_foregroundView];

        _contentView = [UIView new];
        _contentView.backgroundColor = [UIColor clearColor];
        [self addSubview:_contentView];

        _highlightContainerView = [UIView new];
        _highlightContainerView.userInteractionEnabled = NO;
        _highlightContainerView.clipsToBounds = YES;
        _highlightContainerView.layer.cornerCurve = kCACornerCurveCircular;
        [self addSubview:_highlightContainerView];

        _highlightRecognizer = [[EWFGlassHighlightGestureRecognizer alloc] initWithTarget:self action:@selector(nopHighlight)];
        _highlightRecognizer.highlightContainerView = _highlightContainerView;
        _highlightRecognizer.enabled = NO;
        [self addGestureRecognizer:_highlightRecognizer];
    }
    return self;
}

- (void)nopHighlight {}

- (void)setInteractive:(BOOL)interactive {
    _interactive = interactive;
    _highlightRecognizer.enabled = interactive;
}

- (void)setPressedScale:(CGFloat)pressedScale {
    _pressedScale = pressedScale;
    _highlightRecognizer.pressedScale = pressedScale;
}

- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];
    [self updateAppearance];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    [self updateAppearance];
    if (self.onLayout) self.onLayout(self.bounds.size);
}

- (void)updateWithCornerRadius:(CGFloat)radius isDark:(BOOL)isDark style:(EWFGlassStyle)style interactive:(BOOL)interactive {
    _cornerRadius = radius;
    _glassStyle = style;
    self.interactive = interactive;
    [self renderForSize:self.bounds.size isDark:isDark force:YES];
}

- (void)updateAppearance {
    BOOL isDark = [[EWFThemeEngine shared] isDarkEffectiveForTraitCollection:self.traitCollection];
    [self renderForSize:self.bounds.size isDark:isDark force:NO];
}

- (void)renderForSize:(CGSize)size isDark:(BOOL)isDark force:(BOOL)force {
    if (size.width < 2 || size.height < 2) return;
    CGFloat effR = MIN(_cornerRadius, MIN(size.width, size.height) * 0.5);
    const CGFloat inset = 32.0;

    _legacyView.frame = CGRectMake(0, 0, size.width, size.height);
    _contentView.frame = CGRectMake(0, 0, size.width, size.height);
    _highlightContainerView.frame = CGRectMake(0, 0, size.width, size.height);
    _highlightContainerView.layer.cornerRadius = effR;
    _shadowView.frame = CGRectInset(CGRectMake(0, 0, size.width, size.height), -inset, -inset);
    _foregroundView.frame = CGRectInset(CGRectMake(0, 0, size.width, size.height), -inset, -inset);

    [_legacyView updateWithSize:size cornerRadius:effR clearStyle:(_glassStyle == EWFGlassStyleClear)];

    if (!force && CGSizeEqualToSize(size, _lastLayoutSize) && _lastDark == isDark && _lastStyle == _glassStyle && fabs(_lastCornerR - effR) < 0.25) {
        return;
    }
    _lastLayoutSize = size;
    _lastDark = isDark;
    _lastStyle = _glassStyle;
    _lastCornerR = effR;

    _shadowView.image = [EWFGlassBackgroundView generateLegacyShadowImageWithCornerRadius:effR];

    UIColor *fillColor;
    CGFloat borderFactor = 1.0;
    if (_glassStyle == EWFGlassStyleClear) {
        fillColor = isDark
            ? [UIColor colorWithWhite:1.0 alpha:0.14]
            : [UIColor colorWithWhite:1.0 alpha:0.28];
        borderFactor = 1.45;
    } else if (_glassStyle == EWFGlassStyleCustom && _customTintColor) {
        fillColor = _customTintColor;
    } else {
        fillColor = isDark
            ? [UIColor colorWithRed:0.12 green:0.13 blue:0.16 alpha:0.46]
            : [UIColor colorWithWhite:1.0 alpha:0.56];
    }

    _foregroundView.image = [EWFGlassBackgroundView generateLegacyGlassImageWithCornerRadius:effR
                                                                           borderWidthFactor:borderFactor
                                                                                      isDark:isDark
                                                                                   fillColor:fillColor];
}

+ (UIImage *)generateLegacyShadowImageWithCornerRadius:(CGFloat)cornerRadius {
    const CGFloat inset = 32.0;
    const CGFloat innerInset = 0.5;
    CGFloat innerDim = MAX(2.0, cornerRadius * 2.0) + 2.0;
    CGSize size = CGSizeMake(inset * 2.0 + innerDim, inset * 2.0 + innerDim);

    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:size];
    UIImage *img = [renderer imageWithActions:^(UIGraphicsImageRendererContext * _Nonnull ctx) {
        CGContextRef c = ctx.CGContext;
        CGContextClearRect(c, CGRectMake(0, 0, size.width, size.height));
        CGRect rect = CGRectInset(CGRectMake(inset, inset, innerDim, innerDim), innerInset, innerInset);
        UIBezierPath *p = [UIBezierPath bezierPathWithRoundedRect:rect cornerRadius:MAX(1.0, cornerRadius - innerInset)];
        CGContextSetFillColorWithColor(c, [UIColor blackColor].CGColor);
        CGContextSetShadowWithColor(c, CGSizeMake(0, 1.0), 40.0, [UIColor colorWithWhite:0.0 alpha:0.04].CGColor);
        CGContextAddPath(c, p.CGPath);
        CGContextFillPath(c);

        CGContextSetBlendMode(c, kCGBlendModeCopy);
        CGContextSetFillColorWithColor(c, [UIColor clearColor].CGColor);
        CGContextAddPath(c, p.CGPath);
        CGContextFillPath(c);
    }];
    CGFloat cap = inset + cornerRadius;
    return [img resizableImageWithCapInsets:UIEdgeInsetsMake(cap, cap, cap, cap) resizingMode:UIImageResizingModeStretch];
}

+ (UIImage *)generateLegacyGlassImageWithCornerRadius:(CGFloat)cornerRadius
                                    borderWidthFactor:(CGFloat)borderWidthFactor
                                               isDark:(BOOL)isDark
                                            fillColor:(UIColor *)fillColor {
    const CGFloat inset = 32.0;
    CGFloat innerDim = MAX(2.0, cornerRadius * 2.0) + 2.0;
    CGSize innerSize = CGSizeMake(innerDim, innerDim);
    CGSize size = CGSizeMake(innerDim + inset * 2.0, innerDim + inset * 2.0);

    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:size];
    UIImage *img = [renderer imageWithActions:^(UIGraphicsImageRendererContext * _Nonnull ctx) {
        CGContextRef context = ctx.CGContext;
        CGContextClearRect(context, CGRectMake(0, 0, size.width, size.height));

        // Doble sombra externa suave sin rellenar dentro (exacto a Telegram)
        void (^addOuterShadow)(CGFloat, CGFloat) = ^(CGFloat blur, CGFloat alpha) {
            CGContextBeginTransparencyLayer(context, NULL);
            CGContextSaveGState(context);
            CGRect spreadRect = CGRectInset(CGRectMake(inset, inset, innerSize.width, innerSize.height), 0.25, 0.25);
            CGFloat sr = MAX(1.0, cornerRadius - 0.25);
            UIBezierPath *spreadPath = [UIBezierPath bezierPathWithRoundedRect:spreadRect cornerRadius:sr];
            CGContextSetShadowWithColor(context, CGSizeZero, blur, [UIColor colorWithWhite:0.0 alpha:alpha].CGColor);
            CGContextSetFillColorWithColor(context, [UIColor blackColor].CGColor);
            CGContextAddPath(context, spreadPath.CGPath);
            CGContextFillPath(context);

            CGRect cleanRect = CGRectMake(inset, inset, innerSize.width, innerSize.height);
            UIBezierPath *cleanPath = [UIBezierPath bezierPathWithRoundedRect:cleanRect cornerRadius:cornerRadius];
            CGContextSetBlendMode(context, kCGBlendModeCopy);
            CGContextSetFillColorWithColor(context, [UIColor clearColor].CGColor);
            CGContextAddPath(context, cleanPath.CGPath);
            CGContextFillPath(context);
            CGContextSetBlendMode(context, kCGBlendModeNormal);
            CGContextRestoreGState(context);
            CGContextEndTransparencyLayer(context);
        };

        addOuterShadow(30.0, 0.045);
        addOuterShadow(20.0, 0.01);

        // Relleno translucido con tira central estirable de 2pt
        CGRect pillRect = CGRectMake(inset, inset, innerSize.width, innerSize.height);
        UIBezierPath *pillPath = [UIBezierPath bezierPathWithRoundedRect:pillRect cornerRadius:cornerRadius];
        CGContextSetFillColorWithColor(context, fillColor.CGColor);
        CGContextAddPath(context, pillPath.CGPath);
        CGContextFillPath(context);

        // Brillo interior superior sutil contenido en el cap superior
        CGContextSaveGState(context);
        CGContextAddPath(context, pillPath.CGPath);
        CGContextClip(context);

        CGRect innerHighlightRect = CGRectInset(pillRect, 1.5, 1.5);
        UIBezierPath *innerHighlightPath = [UIBezierPath bezierPathWithRoundedRect:innerHighlightRect cornerRadius:MAX(1.0, cornerRadius - 1.5)];
        CGContextAddPath(context, innerHighlightPath.CGPath);
        CGContextClip(context);

        CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
        CGFloat topAlpha = isDark ? 0.08 : 0.22;
        NSArray *hlColors = @[
            (id)[UIColor colorWithWhite:1.0 alpha:topAlpha].CGColor,
            (id)[UIColor colorWithWhite:1.0 alpha:0.0].CGColor
        ];
        CGFloat hlLocs[2] = {0.0, 1.0};
        CGGradientRef hlGrad = CGGradientCreateWithColors(cs, (__bridge CFArrayRef)hlColors, hlLocs);
        CGFloat hlHeight = 2.5;
        CGContextDrawLinearGradient(context, hlGrad,
                                    CGPointMake(CGRectGetMidX(innerHighlightRect), CGRectGetMinY(innerHighlightRect)),
                                    CGPointMake(CGRectGetMidX(innerHighlightRect), CGRectGetMinY(innerHighlightRect) + hlHeight),
                                    0);
        CGGradientRelease(hlGrad);
        CGContextRestoreGState(context);

        // Borde especular Fresnel direccional diagonal (catchlights top-left y bottom-right)
        CGContextSaveGState(context);
        CGContextAddPath(context, pillPath.CGPath);
        CGContextClip(context);

        CGFloat lineWidth = 1.0 * borderWidthFactor;
        CGRect strokeRect = CGRectInset(pillRect, lineWidth * 0.5, lineWidth * 0.5);
        UIBezierPath *strokePath = [UIBezierPath bezierPathWithRoundedRect:strokeRect cornerRadius:MAX(1.0, cornerRadius - lineWidth * 0.5)];
        CGContextSetLineWidth(context, lineWidth);
        CGContextAddPath(context, strokePath.CGPath);
        CGContextReplacePathWithStrokedPath(context);
        CGContextClip(context);

        NSArray *rimColors = isDark
            ? @[
                (id)[UIColor colorWithWhite:1.0 alpha:0.50].CGColor,
                (id)[UIColor colorWithWhite:1.0 alpha:0.14].CGColor,
                (id)[UIColor colorWithWhite:1.0 alpha:0.34].CGColor
              ]
            : @[
                (id)[UIColor colorWithWhite:1.0 alpha:0.92].CGColor,
                (id)[UIColor colorWithWhite:1.0 alpha:0.36].CGColor,
                (id)[UIColor colorWithWhite:1.0 alpha:0.70].CGColor
              ];
        CGFloat rimLocs[3] = {0.0, 0.5, 1.0};
        CGGradientRef rimGrad = CGGradientCreateWithColors(cs, (__bridge CFArrayRef)rimColors, rimLocs);
        CGContextDrawLinearGradient(context, rimGrad,
                                    CGPointMake(CGRectGetMinX(pillRect), CGRectGetMinY(pillRect)),
                                    CGPointMake(CGRectGetMaxX(pillRect), CGRectGetMaxY(pillRect)),
                                    kCGGradientDrawsBeforeStartLocation | kCGGradientDrawsAfterEndLocation);
        CGGradientRelease(rimGrad);
        CGColorSpaceRelease(cs);
        CGContextRestoreGState(context);
    }];

    CGFloat cap = inset + cornerRadius;
    return [img resizableImageWithCapInsets:UIEdgeInsetsMake(cap, cap, cap, cap) resizingMode:UIImageResizingModeStretch];
}

+ (UIImage *)stretchableFilledCircleImageWithDiameter:(CGFloat)diameter color:(UIColor *)color {
    CGFloat d = MAX(4.0, diameter);
    CGSize sz = CGSizeMake(d + 2.0, d + 2.0);
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:sz];
    UIImage *img = [renderer imageWithActions:^(UIGraphicsImageRendererContext * _Nonnull ctx) {
        [color setFill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, sz.width, sz.height) cornerRadius:d * 0.5] fill];
    }];
    CGFloat half = d * 0.5;
    return [img resizableImageWithCapInsets:UIEdgeInsetsMake(half, half, half, half) resizingMode:UIImageResizingModeStretch];
}

@end
