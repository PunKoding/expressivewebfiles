#import <UIKit/UIKit.h>
#import <simd/simd.h>

NS_ASSUME_NONNULL_BEGIN

@interface EWFMotionLightSource : NSObject
+ (instancetype)shared;
@property (nonatomic, assign, readonly) simd_float3 lightDirection;
- (void)startIfNeeded;
- (void)stop;
@end

/**
 * Implementa Apple Liquid Glass sobre Metal:
 * - Trazado de rayos sobre menisco 3D con perfil SDF redondeado y concentricidad.
 * - Refracción óptica real (lensing + dispersión cromática Snell RGB) muestreando el
 *   contenido subyacente (`backdropSourceView`).
 * - Variantes Apple HIG: Regular (blur óptico + adaptación claro/oscuro) y Clear.
 * - Respuesta especular dinámica ligada a CoreMotion y realce interactivo al pulsar.
 */
@interface EWFRaytracedGlassView : UIView

@property (nonatomic, weak, nullable) UIView *backdropSourceView;
@property (nonatomic, assign) CGFloat glassCornerRadius;
@property (nonatomic, assign) BOOL clearVariant;
@property (nonatomic, strong, nullable) UIColor *tintColorOverride;
@property (nonatomic, assign) CGFloat interactionHighlight; // 0.0 .. 1.0

- (void)pulseInteractionHighlight;
- (void)invalidateBackdropNow;

@end

NS_ASSUME_NONNULL_END
