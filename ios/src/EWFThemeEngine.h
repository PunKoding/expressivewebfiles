#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSNotificationName const EWFThemeDidChangeNotification;

/**
 * Boton con auto-clamp de radio circular/continuo en cada layoutSubviews para evitar esquinas afiladas.
 */
@interface EWFPillButton : UIButton
@property (nonatomic, assign) CGFloat desiredCornerRadius;
@property (nonatomic, assign) BOOL capsuleCorners;
- (void)setPillHorizontalPadding:(CGFloat)horizontalPadding;
@end

typedef NS_ENUM(NSInteger, EWFSkinId) {
    EWFSkinAuto = 0,
    EWFSkinLiquidGlass,
    EWFSkinIOS6,
    EWFSkinIOS7,
    EWFSkinIOS9,
    EWFSkinIOS11,
    EWFSkinIOS13,
    EWFSkinIOS16,
    EWFSkinMaterialYou,
    EWFSkinMaterialExpressive
};

typedef NS_ENUM(NSInteger, EWFMonetAccent) {
    EWFMonetIris = 0,
    EWFMonetOcean,
    EWFMonetEmerald,
    EWFMonetAmber,
    EWFMonetCoral,
    EWFMonetTeal,
    EWFMonetIndigo,
    EWFMonetSakura
};

typedef NS_ENUM(NSInteger, EWFAppearanceMode) {
    EWFAppearanceSystem = 0,
    EWFAppearanceLight,
    EWFAppearanceDark
};

typedef NS_ENUM(NSInteger, EWFButtonVariant) {
    EWFButtonVariantFilled = 0,
    EWFButtonVariantTonal,
    EWFButtonVariantOutlined,
    EWFButtonVariantGlass
};

@interface EWFThemeEngine : NSObject

+ (instancetype)shared;

@property (nonatomic, assign) EWFSkinId selectedSkin;
@property (nonatomic, assign) EWFMonetAccent monetAccent;
@property (nonatomic, assign) EWFAppearanceMode appearanceMode;

- (EWFSkinId)resolvedSkin;
- (BOOL)isMaterialYouSkin;
- (BOOL)isMaterialExpressive;
- (BOOL)isLiquidGlass;
- (BOOL)isSkeuomorphicIOS6;
- (BOOL)prefersLargeTitles;
- (BOOL)usesCustomBottomBar;      // YES en Liquid Glass, Material Expressive y Material You
- (BOOL)usesFloatingBottomBar;    // YES en Liquid Glass y Material Expressive

+ (NSArray<NSNumber *> *)allSkinIds;
+ (NSString *)displayNameForSkin:(EWFSkinId)skin;
+ (NSString *)slugForSkin:(EWFSkinId)skin;

+ (NSArray<NSNumber *> *)allMonetAccents;
+ (NSString *)displayNameForMonet:(EWFMonetAccent)accent;
+ (UIColor *)seedColorForMonet:(EWFMonetAccent)accent;
+ (CGFloat)concentricRadiusForOuter:(CGFloat)outerRadius padding:(CGFloat)pad;

- (BOOL)isDarkEffectiveForTraitCollection:(nullable UITraitCollection *)tc;

// Jerarquia tonal completa Material 3 + iOS
- (UIColor *)surfaceColor;
- (UIColor *)surfaceContainerLowestColor;
- (UIColor *)surfaceContainerLowColor;
- (UIColor *)surfaceContainerColor;
- (UIColor *)surfaceContainerHighColor;
- (UIColor *)surfaceContainerHighestColor;

- (UIColor *)primaryColor;
- (UIColor *)onPrimaryColor;
- (UIColor *)primaryContainerColor;
- (UIColor *)onPrimaryContainerColor;

- (UIColor *)secondaryContainerColor;
- (UIColor *)onSecondaryContainerColor;
- (UIColor *)tertiaryContainerColor;
- (UIColor *)onTertiaryContainerColor;

- (UIColor *)onSurfaceColor;
- (UIColor *)onSurfaceVariantColor;
- (UIColor *)outlineColor;
- (UIColor *)outlineVariantColor;

// Compatibilidad directa
- (UIColor *)backgroundColor;
- (UIColor *)cardColor;
- (UIColor *)secondaryCardColor;
- (UIColor *)accentColor;
- (UIColor *)accentContainerColor;
- (UIColor *)onAccentColor;
- (UIColor *)textColor;
- (UIColor *)secondaryTextColor;
- (UIColor *)borderColor;

- (CGFloat)cardCornerRadius;
- (CGFloat)innerCornerRadius;
- (CGFloat)buttonCornerRadius;
- (CGFloat)borderWidth;

// Tipografia fiel por diseño (Google Sans geometric en Material You, SF en Apple)
- (UIFont *)editorialTitleFontOfSize:(CGFloat)sz;
- (UIFont *)titleFontOfSize:(CGFloat)sz;
- (UIFont *)sectionFontOfSize:(CGFloat)sz;
- (UIFont *)bodyFontOfSize:(CGFloat)sz;
- (UIFont *)captionFontOfSize:(CGFloat)sz;

// Badges del explorador de archivos
- (void)badgeBackground:(UIColor *_Nullable *_Nonnull)bgOut
             foreground:(UIColor *_Nullable *_Nonnull)fgOut
                 radius:(CGFloat *)radiusOut
                  isDir:(BOOL)isDir
              isArchive:(BOOL)isArchive
                isMedia:(BOOL)isMedia
               selected:(BOOL)selected;

// Estilizado directo UIKit
- (void)applyWindowAppearance:(nullable UIWindow *)window;
- (void)applyNavigationBarAppearance:(UINavigationBar *)navBar;
- (void)applyTabBarAppearance:(UITabBar *)tabBar;
- (void)applyBackgroundToView:(UIView *)view;
- (void)styleCardView:(UIView *)card;
- (void)styleButton:(UIButton *)btn primary:(BOOL)primary;
- (void)styleButton:(UIButton *)btn variant:(EWFButtonVariant)variant;
- (void)attachSpringPhysicsToControl:(UIControl *)control;

// Exportacion JSON para sincronizar el Portal Web
- (NSDictionary<NSString *, id> *)webThemeDictionary;

@end

NS_ASSUME_NONNULL_END
