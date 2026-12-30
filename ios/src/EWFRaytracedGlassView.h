#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, EWFGlassStyle) {
    EWFGlassStylePanel = 0, // Regular frosted glass (colorMatrix + gaussianBlur 2.0 + 0.70 light / 0.11@0.85 dark fill)
    EWFGlassStyleClear,     // Transparent clear glass (gaussianBlur + double specular rim)
    EWFGlassStyleCustom     // Tinted glass
};

FOUNDATION_EXPORT CALayer *_Nullable EWFCreateBackdropLayer(void);
FOUNDATION_EXPORT NSObject *_Nullable EWFMakeCAFilter(NSString *name);
FOUNDATION_EXPORT NSValue *EWFCAColorMatrixValue(const float *matrix);

/**
 * Replica exacta de `TouchEffect` + `GlassHighlightGestureRecognizer` (Telegram-iOS).
 * Proporciona fisica elastica CASpringAnimation en `sublayerTransform` (inflado al tocar +
 * estiramiento direccional al arrastrar) y brillo especular radial de 300pt bajo el dedo.
 */
@interface EWFGlassHighlightGestureRecognizer : UIGestureRecognizer <UIGestureRecognizerDelegate>
@property (nonatomic, weak, nullable) UIView *highlightContainerView;
@property (nonatomic, weak, nullable) UIView *touchEffectView;
@property (nonatomic, assign) CGFloat pressedScale; // <= 0 usa escala adaptativa (+20pt)
@end

/**
 * Replica exacta de `LegacyGlassView` (Telegram-iOS):
 * usa `CABackdropLayer` + `CAFilter` (`colorMatrix` + `gaussianBlur`) a 60 FPS GPU.
 */
@interface EWFLegacyGlassView : UIView
- (void)updateWithSize:(CGSize)size cornerRadius:(CGFloat)cornerRadius clearStyle:(BOOL)clearStyle;
@end

/**
 * Replica exacta de `GlassBackgroundView` (Telegram-iOS):
 * sombra externa estirada + EWFLegacyGlassView (CABackdropLayer) + foreground especular
 * diagonal asimetrico + TouchEffect interactivo + upgrade dinamico a UIGlassEffect en iOS 26+.
 */
@interface EWFGlassBackgroundView : UIView

@property (nonatomic, strong, readonly) UIView *contentView;
@property (nonatomic, assign) EWFGlassStyle glassStyle;
@property (nonatomic, strong, nullable) UIColor *customTintColor;
@property (nonatomic, assign) CGFloat cornerRadius;
@property (nonatomic, assign) BOOL interactive;
@property (nonatomic, assign) CGFloat pressedScale;
@property (nonatomic, copy, nullable) void (^onLayout)(CGSize size);

- (void)updateAppearance;
- (void)updateWithCornerRadius:(CGFloat)radius isDark:(BOOL)isDark style:(EWFGlassStyle)style interactive:(BOOL)interactive;

+ (UIImage *)generateLegacyShadowImageWithCornerRadius:(CGFloat)cornerRadius;
+ (UIImage *)generateLegacyGlassImageWithCornerRadius:(CGFloat)cornerRadius
                                    borderWidthFactor:(CGFloat)borderWidthFactor
                                               isDark:(BOOL)isDark
                                            fillColor:(UIColor *)fillColor;
+ (UIImage *)stretchableFilledCircleImageWithDiameter:(CGFloat)diameter color:(UIColor *)color;

@end

NS_ASSUME_NONNULL_END
