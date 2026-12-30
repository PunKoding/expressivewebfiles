#import "EWFThemeEngine.h"
#import "EWFI18n.h"
#import <QuartzCore/QuartzCore.h>

NSNotificationName const EWFThemeDidChangeNotification = @"EWFThemeDidChangeNotification";

@implementation EWFPillButton

- (void)setPillHorizontalPadding:(CGFloat)horizontalPadding {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    self.contentEdgeInsets = UIEdgeInsetsMake(0, horizontalPadding, 0, horizontalPadding);
#pragma clang diagnostic pop
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat minDim = MIN(self.bounds.size.width, self.bounds.size.height);
    if (minDim > 0.5) {
        CGFloat maxR = minDim * 0.5;
        self.layer.cornerCurve = self.capsuleCorners ? kCACornerCurveCircular : kCACornerCurveContinuous;
        self.layer.cornerRadius = self.capsuleCorners ? maxR : MIN(self.desiredCornerRadius, maxR);
    }
}

@end

static NSString *const kPrefSkin = @"ewf_theme_skin_v1";
static NSString *const kPrefMonet = @"ewf_theme_monet_v1";
static NSString *const kPrefAppearance = @"ewf_theme_appearance_v1";

static UIColor *EWFHex(uint32_t rgb) {
    return [UIColor colorWithRed:((rgb >> 16) & 0xFF) / 255.0
                           green:((rgb >> 8) & 0xFF) / 255.0
                            blue:(rgb & 0xFF) / 255.0
                           alpha:1.0];
}

static NSString *EWFColorToHex(UIColor *c) {
    CGFloat r = 0, g = 0, b = 0, a = 1;
    UIColor *resolved = [c resolvedColorWithTraitCollection:[UITraitCollection currentTraitCollection]];
    if (![resolved getRed:&r green:&g blue:&b alpha:&a]) return @"#007AFF";
    int ri = (int)llround(fmin(1.0, fmax(0.0, r)) * 255.0);
    int gi = (int)llround(fmin(1.0, fmax(0.0, g)) * 255.0);
    int bi = (int)llround(fmin(1.0, fmax(0.0, b)) * 255.0);
    return [NSString stringWithFormat:@"#%02X%02X%02X", ri, gi, bi];
}

typedef struct {
    uint32_t surface, surfaceLow, surfaceCont, surfaceHigh, surfaceHighest;
    uint32_t primary, onPrimary, priCont, onPriCont;
    uint32_t secCont, onSecCont, tertCont, onTertCont;
    uint32_t onSurface, onSurfaceVar, outline, outlineVar;
} EWFTokenTuple;

// Paletas identicas a ThemeTokens.java de Android (Iris, Ocean, Emerald, Amber, Coral, Teal, Indigo, Sakura)
static EWFTokenTuple EWFMonetTuple(EWFMonetAccent accent, BOOL dark, BOOL expressive) {
    switch (accent) {
        case EWFMonetOcean:
            return dark
                ? (EWFTokenTuple){0x101418, 0x181C20, 0x1C2024, 0x262B30, 0x31363B, 0x9ECAFF, 0x003258, 0x00497D, 0xD1E4FF, 0x3B4858, 0xD7E3F7, 0x523F5F, 0xF2DAFF, 0xE0E2E8, 0xC3C7CF, 0x8D9199, 0x43474E}
                : (EWFTokenTuple){0xF8F9FF, 0xF2F4FC, 0xECEEF6, 0xE6E8F0, 0xE0E2EC, 0x0061A4, 0xFFFFFF, 0xD1E4FF, 0x001D36, 0xD7E3F7, 0x101C2B, 0xF2DAFF, 0x251431, 0x191C20, 0x43474E, 0x73777F, 0xC3C7CF};
        case EWFMonetEmerald:
            return dark
                ? (EWFTokenTuple){0x0F1512, 0x171D1A, 0x1B211E, 0x252B28, 0x303633, 0x6DDBAC, 0x003826, 0x005138, 0x89F8C7, 0x354B41, 0xCFE9DB, 0x244C5D, 0xC2E8FD, 0xDFE4DF, 0xBFC9C2, 0x89938D, 0x404944}
                : (EWFTokenTuple){0xF5FBF6, 0xEFF6F1, 0xE9F0EB, 0xE3EBE5, 0xDCE4DF, 0x006C4C, 0xFFFFFF, 0x89F8C7, 0x002114, 0xCFE9DB, 0x092016, 0xC2E8FD, 0x001F2A, 0x171D1A, 0x404944, 0x707973, 0xBFC9C2};
        case EWFMonetAmber:
            return dark
                ? (EWFTokenTuple){0x17130B, 0x201B13, 0x241F17, 0x2F2921, 0x3A332B, 0xFFB951, 0x452B00, 0x633F00, 0xFFDDB3, 0x56432B, 0xFBDEBC, 0x3A4C2A, 0xD4EAB9, 0xECE1D4, 0xD2C4B4, 0x9B8F80, 0x4F4539}
                : (EWFTokenTuple){0xFFF8F3, 0xFAF2E9, 0xF4ECE3, 0xEDE6DD, 0xE7E0D7, 0x825500, 0xFFFFFF, 0xFFDDB3, 0x291800, 0xFBDEBC, 0x271904, 0xD4EAB9, 0x102004, 0x211B13, 0x4F4539, 0x817567, 0xD2C4B4};
        case EWFMonetCoral:
            return dark
                ? (EWFTokenTuple){0x1A1112, 0x22191A, 0x271D1E, 0x322728, 0x3D3233, 0xFFB3B4, 0x5F131C, 0x7E2930, 0xFFDAD9, 0x5D3F40, 0xFFDAD9, 0x5B4319, 0xFFDEA6, 0xF0DEDF, 0xD7C1C1, 0x9F8C8C, 0x524343}
                : (EWFTokenTuple){0xFFF8F7, 0xFCEFEE, 0xF6EAE9, 0xEFE3E3, 0xE9DDDD, 0x9C4146, 0xFFFFFF, 0xFFDAD9, 0x400009, 0xFFDAD9, 0x2C1516, 0xFFDEA6, 0x281800, 0x22191A, 0x524343, 0x857373, 0xD7C1C1};
        case EWFMonetTeal:
            return dark
                ? (EWFTokenTuple){0x0E1416, 0x171D1F, 0x1B2123, 0x252B2D, 0x303639, 0x4FD8EB, 0x00363D, 0x004F58, 0x97F0FF, 0x334A4F, 0xCDE7EC, 0x3B4664, 0xDAE2FF, 0xDEE3E5, 0xBFC8CA, 0x899294, 0x3F484A}
                : (EWFTokenTuple){0xF5FAFB, 0xEFF5F6, 0xE9EFF0, 0xE3E9EB, 0xDEE4E5, 0x006874, 0xFFFFFF, 0x97F0FF, 0x001F24, 0xCDE7EC, 0x051F23, 0xDAE2FF, 0x0E1B37, 0x171D1E, 0x3F484A, 0x6F797B, 0xBFC8CA};
        case EWFMonetIndigo:
            return dark
                ? (EWFTokenTuple){0x12131B, 0x1A1B24, 0x1E1F28, 0x282A34, 0x333540, 0xBAC3FF, 0x162780, 0x2E3F99, 0xDEE1FF, 0x434659, 0xDFE1F9, 0x5E3C54, 0xFFD7F0, 0xE3E1EC, 0xC6C5D0, 0x90909A, 0x45464F}
                : (EWFTokenTuple){0xFAF8FF, 0xF3F2FC, 0xEDEBF6, 0xE7E6F0, 0xE2E1EC, 0x3F51B5, 0xFFFFFF, 0xDEE1FF, 0x000F5C, 0xDFE1F9, 0x171A2C, 0xFFD7F0, 0x2D1227, 0x1A1B21, 0x45464F, 0x767680, 0xC6C5D0};
        case EWFMonetSakura:
            return dark
                ? (EWFTokenTuple){0x181116, 0x20191E, 0x251D22, 0x30272D, 0x3B3238, 0xFFAEEB, 0x581552, 0x722D6B, 0xFFD7F3, 0x544150, 0xF6DBEF, 0x663C2E, 0xFFDBD1, 0xEDE0E7, 0xD1C2CB, 0x9A8D95, 0x4E444B}
                : (EWFTokenTuple){0xFFF7FA, 0xFBF0F6, 0xF4EAEF, 0xEEE4EA, 0xE8DFE4, 0x8E4585, 0xFFFFFF, 0xFFD7F3, 0x380036, 0xF6DBEF, 0x261624, 0xFFDBD1, 0x321208, 0x21191E, 0x4E444B, 0x7F747B, 0xD1C2CB};
        case EWFMonetIris:
        default:
            if (expressive) {
                return dark
                    ? (EWFTokenTuple){0x131313, 0x1B1B1B, 0x1F1F1F, 0x2A2A2A, 0x353535, 0xCABEFF, 0x322075, 0x49398C, 0xE6DEFF, 0x484458, 0xE6DFF9, 0x623B4B, 0xFFD8E5, 0xE2E2E2, 0xC6C6C6, 0x919191, 0x474747}
                    : (EWFTokenTuple){0xFAF8FF, 0xF4F1FA, 0xEEEBF6, 0xE7E3F0, 0xDEDAE8, 0x5D43A6, 0xFFFFFF, 0xE6DEFF, 0x1E0B5C, 0xE4DFF8, 0x1D192B, 0xFFD8E6, 0x3B0721, 0x1C1B22, 0x484552, 0x787484, 0xCAC5D6};
            }
            return dark
                ? (EWFTokenTuple){0x141218, 0x1D1B20, 0x211F26, 0x2B2930, 0x36343B, 0xD0BCFF, 0x381E72, 0x4F378B, 0xEADDFF, 0x4A4458, 0xE8DEF8, 0x633B48, 0xFFD8E4, 0xE6E0E9, 0xCAC4D0, 0x938F99, 0x49454F}
                : (EWFTokenTuple){0xFEF7FF, 0xF7F2FA, 0xF3EDF7, 0xECE6F0, 0xE6E0E9, 0x6750A4, 0xFFFFFF, 0xEADDFF, 0x21005D, 0xE8DEF8, 0x1D192B, 0xFFD8E4, 0x31111D, 0x1D1B20, 0x49454F, 0x79747E, 0xCAC4D0};
    }
}

@implementation EWFThemeEngine

+ (instancetype)shared {
    static EWFThemeEngine *inst = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        inst = [[EWFThemeEngine alloc] init];
    });
    return inst;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
        _selectedSkin = (EWFSkinId)[ud integerForKey:kPrefSkin];
        _monetAccent = (EWFMonetAccent)[ud integerForKey:kPrefMonet];
        _appearanceMode = (EWFAppearanceMode)[ud integerForKey:kPrefAppearance];
    }
    return self;
}

- (void)setSelectedSkin:(EWFSkinId)selectedSkin {
    if (_selectedSkin == selectedSkin) return;
    _selectedSkin = selectedSkin;
    [[NSUserDefaults standardUserDefaults] setInteger:selectedSkin forKey:kPrefSkin];
    [[NSNotificationCenter defaultCenter] postNotificationName:EWFThemeDidChangeNotification object:self];
}

- (void)setMonetAccent:(EWFMonetAccent)monetAccent {
    if (_monetAccent == monetAccent) return;
    _monetAccent = monetAccent;
    [[NSUserDefaults standardUserDefaults] setInteger:monetAccent forKey:kPrefMonet];
    [[NSNotificationCenter defaultCenter] postNotificationName:EWFThemeDidChangeNotification object:self];
}

- (void)setAppearanceMode:(EWFAppearanceMode)appearanceMode {
    if (_appearanceMode == appearanceMode) return;
    _appearanceMode = appearanceMode;
    [[NSUserDefaults standardUserDefaults] setInteger:appearanceMode forKey:kPrefAppearance];
    [[NSNotificationCenter defaultCenter] postNotificationName:EWFThemeDidChangeNotification object:self];
}

- (EWFSkinId)resolvedSkin {
    if (_selectedSkin != EWFSkinAuto) return _selectedSkin;
    NSInteger major = [NSProcessInfo processInfo].operatingSystemVersion.majorVersion;
    if (major >= 19) return EWFSkinLiquidGlass;
    if (major >= 16) return EWFSkinIOS16;
    if (major >= 13) return EWFSkinIOS13;
    if (major >= 11) return EWFSkinIOS11;
    if (major >= 9)  return EWFSkinIOS9;
    if (major >= 7)  return EWFSkinIOS7;
    return EWFSkinIOS6;
}

- (BOOL)isMaterialYouSkin {
    EWFSkinId s = [self resolvedSkin];
    return (s == EWFSkinMaterialYou || s == EWFSkinMaterialExpressive);
}

- (BOOL)isMaterialExpressive {
    return [self resolvedSkin] == EWFSkinMaterialExpressive;
}

- (BOOL)isLiquidGlass {
    return [self resolvedSkin] == EWFSkinLiquidGlass;
}

- (BOOL)isSkeuomorphicIOS6 {
    return [self resolvedSkin] == EWFSkinIOS6;
}

- (BOOL)prefersLargeTitles {
    EWFSkinId s = [self resolvedSkin];
    return (s == EWFSkinIOS11 || s == EWFSkinIOS13 || s == EWFSkinIOS16 || s == EWFSkinLiquidGlass);
}

- (BOOL)usesCustomBottomBar {
    EWFSkinId s = [self resolvedSkin];
    return (s == EWFSkinLiquidGlass || s == EWFSkinMaterialExpressive || s == EWFSkinMaterialYou);
}

- (BOOL)usesFloatingBottomBar {
    EWFSkinId s = [self resolvedSkin];
    return (s == EWFSkinLiquidGlass || s == EWFSkinMaterialExpressive);
}

+ (NSArray<NSNumber *> *)allSkinIds {
    return @[
        @(EWFSkinAuto), @(EWFSkinLiquidGlass), @(EWFSkinIOS6), @(EWFSkinIOS7),
        @(EWFSkinIOS9), @(EWFSkinIOS11), @(EWFSkinIOS13), @(EWFSkinIOS16),
        @(EWFSkinMaterialYou), @(EWFSkinMaterialExpressive)
    ];
}

+ (NSString *)displayNameForSkin:(EWFSkinId)skin {
    switch (skin) {
        case EWFSkinAuto: return [EWFI18n tr:@"skin_auto"];
        case EWFSkinLiquidGlass: return @"Liquid Glass (Apple HIG)";
        case EWFSkinIOS6: return [EWFI18n tr:@"skin_ios6"];
        case EWFSkinIOS7: return @"iOS 7–8 (Flat & Blur)";
        case EWFSkinIOS9: return @"iOS 9–10 (San Francisco)";
        case EWFSkinIOS11: return @"iOS 11–12 (Large Titles)";
        case EWFSkinIOS13: return @"iOS 13–15 (Inset Cards)";
        case EWFSkinIOS16: return @"iOS 16–18 (Dynamic)";
        case EWFSkinMaterialYou: return @"Material You (Android 12–15)";
        case EWFSkinMaterialExpressive: return @"Material 3 Expressive (Android 16+)";
    }
}

+ (NSString *)slugForSkin:(EWFSkinId)skin {
    switch (skin) {
        case EWFSkinAuto: return @"auto";
        case EWFSkinLiquidGlass: return @"liquid_glass";
        case EWFSkinIOS6: return @"ios6";
        case EWFSkinIOS7: return @"ios7";
        case EWFSkinIOS9: return @"ios9";
        case EWFSkinIOS11: return @"ios11";
        case EWFSkinIOS13: return @"ios13";
        case EWFSkinIOS16: return @"ios16";
        case EWFSkinMaterialYou: return @"material_you";
        case EWFSkinMaterialExpressive: return @"material_expressive";
    }
}

+ (NSArray<NSNumber *> *)allMonetAccents {
    return @[
        @(EWFMonetIris), @(EWFMonetOcean), @(EWFMonetEmerald), @(EWFMonetAmber),
        @(EWFMonetCoral), @(EWFMonetTeal), @(EWFMonetIndigo), @(EWFMonetSakura)
    ];
}

+ (NSString *)displayNameForMonet:(EWFMonetAccent)accent {
    switch (accent) {
        case EWFMonetIris: return @"Iris";
        case EWFMonetOcean: return @"Ocean";
        case EWFMonetEmerald: return @"Emerald";
        case EWFMonetAmber: return @"Amber";
        case EWFMonetCoral: return @"Coral";
        case EWFMonetTeal: return @"Teal";
        case EWFMonetIndigo: return @"Indigo";
        case EWFMonetSakura: return @"Sakura";
    }
}

+ (UIColor *)seedColorForMonet:(EWFMonetAccent)accent {
    switch (accent) {
        case EWFMonetIris: return EWFHex(0x6750A4);
        case EWFMonetOcean: return EWFHex(0x0061A4);
        case EWFMonetEmerald: return EWFHex(0x006C4C);
        case EWFMonetAmber: return EWFHex(0x825500);
        case EWFMonetCoral: return EWFHex(0x9C4146);
        case EWFMonetTeal: return EWFHex(0x006874);
        case EWFMonetIndigo: return EWFHex(0x3F51B5);
        case EWFMonetSakura: return EWFHex(0x8E4585);
    }
}

+ (CGFloat)concentricRadiusForOuter:(CGFloat)outerRadius padding:(CGFloat)pad {
    return MAX(6.0, outerRadius - pad);
}

- (BOOL)isDarkEffectiveForTraitCollection:(nullable UITraitCollection *)tc {
    if ([self isSkeuomorphicIOS6]) return NO;
    if (_appearanceMode == EWFAppearanceDark) return YES;
    if (_appearanceMode == EWFAppearanceLight) return NO;
    UITraitCollection *eff = tc ?: [UITraitCollection currentTraitCollection];
    return eff.userInterfaceStyle == UIUserInterfaceStyleDark;
}

- (UIColor *)dynamicTokenFromKeyPath:(uint32_t (^)(EWFTokenTuple t))picker fallbackLight:(UIColor *)l dark:(UIColor *)d {
    __weak typeof(self) ws = self;
    return [UIColor colorWithDynamicProvider:^UIColor * _Nonnull(UITraitCollection * _Nonnull tc) {
        BOOL dark = [ws isDarkEffectiveForTraitCollection:tc];
        if ([ws isMaterialYouSkin]) {
            EWFTokenTuple tup = EWFMonetTuple(ws.monetAccent, dark, [ws isMaterialExpressive]);
            return EWFHex(picker(tup));
        }
        return dark ? d : l;
    }];
}

- (UIColor *)surfaceColor {
    EWFSkinId s = [self resolvedSkin];
    if (s == EWFSkinIOS6) return EWFHex(0xCBD2D8);
    if (s == EWFSkinIOS7 || s == EWFSkinIOS9) return [self dynamicTokenFromKeyPath:^uint32_t(EWFTokenTuple t){return t.surface;} fallbackLight:EWFHex(0xEFEFF4) dark:EWFHex(0x000000)];
    if (s == EWFSkinLiquidGlass) return [self dynamicTokenFromKeyPath:^uint32_t(EWFTokenTuple t){return t.surface;} fallbackLight:EWFHex(0xF2F5F9) dark:EWFHex(0x000000)];
    return [self dynamicTokenFromKeyPath:^uint32_t(EWFTokenTuple t){return t.surface;} fallbackLight:EWFHex(0xF2F2F7) dark:EWFHex(0x000000)];
}

- (UIColor *)surfaceContainerLowestColor {
    return [self dynamicTokenFromKeyPath:^uint32_t(EWFTokenTuple t){return t.surfaceLow;} fallbackLight:[UIColor whiteColor] dark:EWFHex(0x141416)];
}

- (UIColor *)surfaceContainerLowColor {
    return [self dynamicTokenFromKeyPath:^uint32_t(EWFTokenTuple t){return t.surfaceLow;} fallbackLight:[UIColor whiteColor] dark:EWFHex(0x1C1C1E)];
}

- (UIColor *)surfaceContainerColor {
    return [self dynamicTokenFromKeyPath:^uint32_t(EWFTokenTuple t){return t.surfaceCont;} fallbackLight:[UIColor whiteColor] dark:EWFHex(0x1C1C1E)];
}

- (UIColor *)surfaceContainerHighColor {
    return [self dynamicTokenFromKeyPath:^uint32_t(EWFTokenTuple t){return t.surfaceHigh;} fallbackLight:EWFHex(0xE8EAEE) dark:EWFHex(0x2C2C2E)];
}

- (UIColor *)surfaceContainerHighestColor {
    return [self dynamicTokenFromKeyPath:^uint32_t(EWFTokenTuple t){return t.surfaceHighest;} fallbackLight:EWFHex(0xE5E5EA) dark:EWFHex(0x3A3A3C)];
}

- (UIColor *)primaryColor {
    EWFSkinId s = [self resolvedSkin];
    if (s == EWFSkinIOS6) return EWFHex(0x235BA8);
    if (s == EWFSkinLiquidGlass) return [self dynamicTokenFromKeyPath:^uint32_t(EWFTokenTuple t){return t.primary;} fallbackLight:EWFHex(0x007AFF) dark:EWFHex(0x0A84FF)];
    return [self dynamicTokenFromKeyPath:^uint32_t(EWFTokenTuple t){return t.primary;} fallbackLight:EWFHex(0x007AFF) dark:EWFHex(0x0A84FF)];
}

- (UIColor *)onPrimaryColor {
    return [self dynamicTokenFromKeyPath:^uint32_t(EWFTokenTuple t){return t.onPrimary;} fallbackLight:[UIColor whiteColor] dark:[UIColor whiteColor]];
}

- (UIColor *)primaryContainerColor {
    if ([self resolvedSkin] == EWFSkinIOS6) return EWFHex(0xD8E5F4);
    return [self dynamicTokenFromKeyPath:^uint32_t(EWFTokenTuple t){return t.priCont;}
                           fallbackLight:[EWFHex(0x007AFF) colorWithAlphaComponent:0.13]
                                    dark:[EWFHex(0x0A84FF) colorWithAlphaComponent:0.22]];
}

- (UIColor *)onPrimaryContainerColor {
    if ([self resolvedSkin] == EWFSkinIOS6) return EWFHex(0x1A3D6B);
    return [self dynamicTokenFromKeyPath:^uint32_t(EWFTokenTuple t){return t.onPriCont;}
                           fallbackLight:EWFHex(0x0055C4)
                                    dark:EWFHex(0x82C0FF)];
}

- (UIColor *)secondaryContainerColor {
    return [self dynamicTokenFromKeyPath:^uint32_t(EWFTokenTuple t){return t.secCont;} fallbackLight:EWFHex(0xE8EEF7) dark:EWFHex(0x28303D)];
}

- (UIColor *)onSecondaryContainerColor {
    return [self dynamicTokenFromKeyPath:^uint32_t(EWFTokenTuple t){return t.onSecCont;} fallbackLight:EWFHex(0x1B2638) dark:EWFHex(0xDDE8F8)];
}

- (UIColor *)tertiaryContainerColor {
    return [self dynamicTokenFromKeyPath:^uint32_t(EWFTokenTuple t){return t.tertCont;} fallbackLight:EWFHex(0xFFF0DC) dark:EWFHex(0x47341B)];
}

- (UIColor *)onTertiaryContainerColor {
    return [self dynamicTokenFromKeyPath:^uint32_t(EWFTokenTuple t){return t.onTertCont;} fallbackLight:EWFHex(0x523100) dark:EWFHex(0xFFDDAE)];
}

- (UIColor *)onSurfaceColor {
    if ([self isSkeuomorphicIOS6]) return EWFHex(0x1D2228);
    return [self dynamicTokenFromKeyPath:^uint32_t(EWFTokenTuple t){return t.onSurface;} fallbackLight:EWFHex(0x111318) dark:EWFHex(0xF3F6FA)];
}

- (UIColor *)onSurfaceVariantColor {
    if ([self isSkeuomorphicIOS6]) return EWFHex(0x525D6B);
    return [self dynamicTokenFromKeyPath:^uint32_t(EWFTokenTuple t){return t.onSurfaceVar;} fallbackLight:EWFHex(0x636B78) dark:EWFHex(0x9BA3B0)];
}

- (UIColor *)outlineColor {
    return [self dynamicTokenFromKeyPath:^uint32_t(EWFTokenTuple t){return t.outline;} fallbackLight:EWFHex(0x8E939D) dark:EWFHex(0x636B78)];
}

- (UIColor *)outlineVariantColor {
    if ([self isSkeuomorphicIOS6]) return EWFHex(0x9AA3AF);
    if ([self isLiquidGlass]) {
        return [UIColor colorWithDynamicProvider:^UIColor * _Nonnull(UITraitCollection * _Nonnull tc) {
            return [self isDarkEffectiveForTraitCollection:tc] ? [UIColor colorWithWhite:1.0 alpha:0.18] : [UIColor colorWithWhite:0.0 alpha:0.08];
        }];
    }
    return [self dynamicTokenFromKeyPath:^uint32_t(EWFTokenTuple t){return t.outlineVar;} fallbackLight:EWFHex(0xD5DBE3) dark:EWFHex(0x2F3540)];
}

- (UIColor *)backgroundColor { return [self surfaceColor]; }
- (UIColor *)cardColor { return [self isMaterialYouSkin] ? [self surfaceContainerLowColor] : [self surfaceContainerColor]; }
- (UIColor *)secondaryCardColor { return [self surfaceContainerHighColor]; }
- (UIColor *)accentColor { return [self primaryColor]; }
- (UIColor *)accentContainerColor { return [self primaryContainerColor]; }
- (UIColor *)onAccentColor { return [self onPrimaryColor]; }
- (UIColor *)textColor { return [self onSurfaceColor]; }
- (UIColor *)secondaryTextColor { return [self onSurfaceVariantColor]; }
- (UIColor *)borderColor { return [self outlineVariantColor]; }

- (CGFloat)cardCornerRadius {
    switch ([self resolvedSkin]) {
        case EWFSkinIOS6: return 10.0;
        case EWFSkinIOS7: return 8.0;
        case EWFSkinIOS9: return 12.0;
        case EWFSkinIOS11: return 14.0;
        case EWFSkinIOS13: return 16.0;
        case EWFSkinIOS16: return 20.0;
        case EWFSkinLiquidGlass: return 26.0; // Apple HIG concentricity base
        case EWFSkinMaterialYou: return 24.0; // Android 12-15 M3 card
        case EWFSkinMaterialExpressive: return 28.0; // Android 16+ M3 Expressive card
        default: return 18.0;
    }
}

- (CGFloat)innerCornerRadius {
    return [EWFThemeEngine concentricRadiusForOuter:[self cardCornerRadius] padding:12.0];
}

- (CGFloat)buttonCornerRadius {
    switch ([self resolvedSkin]) {
        case EWFSkinIOS6: return 8.0;
        case EWFSkinIOS7: return 6.0;
        case EWFSkinIOS9: return 10.0;
        case EWFSkinIOS11:
        case EWFSkinIOS13: return 12.0;
        case EWFSkinIOS16:
        case EWFSkinLiquidGlass:
        case EWFSkinMaterialYou:
        case EWFSkinMaterialExpressive: return 24.0; // full pill
        default: return 16.0;
    }
}

- (CGFloat)borderWidth {
    if ([self isSkeuomorphicIOS6]) return 1.0;
    if ([self resolvedSkin] == EWFSkinIOS7) return 0.5;
    if ([self isMaterialYouSkin]) return 0.0; // M3 usa elevacion tonal sin bordes duros
    return 0.5;
}

- (UIFont *)editorialTitleFontOfSize:(CGFloat)sz {
    if ([self isMaterialYouSkin]) {
        return [UIFont fontWithName:@"AvenirNext-Bold" size:sz] ?: [UIFont systemFontOfSize:sz weight:UIFontWeightBold];
    }
    if ([self isSkeuomorphicIOS6]) {
        return [UIFont fontWithName:@"HelveticaNeue-Bold" size:sz] ?: [UIFont boldSystemFontOfSize:sz];
    }
    if ([self isLiquidGlass]) {
        UIFontDescriptor *d = [[UIFont systemFontOfSize:sz weight:UIFontWeightBold].fontDescriptor fontDescriptorWithDesign:UIFontDescriptorSystemDesignRounded];
        return d ? [UIFont fontWithDescriptor:d size:sz] : [UIFont systemFontOfSize:sz weight:UIFontWeightBold];
    }
    return [UIFont systemFontOfSize:sz weight:UIFontWeightBold];
}

- (UIFont *)titleFontOfSize:(CGFloat)sz {
    if ([self isMaterialYouSkin]) {
        return [UIFont fontWithName:@"AvenirNext-DemiBold" size:sz] ?: [UIFont systemFontOfSize:sz weight:UIFontWeightSemibold];
    }
    if ([self isSkeuomorphicIOS6]) {
        return [UIFont fontWithName:@"HelveticaNeue-Bold" size:sz] ?: [UIFont boldSystemFontOfSize:sz];
    }
    if ([self resolvedSkin] == EWFSkinIOS7) {
        return [UIFont systemFontOfSize:sz weight:UIFontWeightLight];
    }
    if ([self isLiquidGlass] || [self resolvedSkin] == EWFSkinIOS16) {
        UIFontDescriptor *d = [[UIFont systemFontOfSize:sz weight:UIFontWeightSemibold].fontDescriptor fontDescriptorWithDesign:UIFontDescriptorSystemDesignRounded];
        return d ? [UIFont fontWithDescriptor:d size:sz] : [UIFont systemFontOfSize:sz weight:UIFontWeightSemibold];
    }
    return [UIFont systemFontOfSize:sz weight:UIFontWeightSemibold];
}

- (UIFont *)sectionFontOfSize:(CGFloat)sz {
    if ([self isMaterialYouSkin]) {
        return [UIFont fontWithName:@"AvenirNext-DemiBold" size:sz] ?: [UIFont systemFontOfSize:sz weight:UIFontWeightSemibold];
    }
    return [UIFont systemFontOfSize:sz weight:UIFontWeightSemibold];
}

- (UIFont *)bodyFontOfSize:(CGFloat)sz {
    if ([self isMaterialYouSkin]) {
        return [UIFont fontWithName:@"AvenirNext-Medium" size:sz] ?: [UIFont systemFontOfSize:sz weight:UIFontWeightMedium];
    }
    if ([self isSkeuomorphicIOS6]) {
        return [UIFont fontWithName:@"HelveticaNeue" size:sz] ?: [UIFont systemFontOfSize:sz];
    }
    if ([self resolvedSkin] == EWFSkinIOS7) {
        return [UIFont systemFontOfSize:sz weight:UIFontWeightRegular];
    }
    return [UIFont systemFontOfSize:sz weight:UIFontWeightMedium];
}

- (UIFont *)captionFontOfSize:(CGFloat)sz {
    if ([self isMaterialYouSkin]) {
        return [UIFont fontWithName:@"AvenirNext-Regular" size:sz] ?: [UIFont systemFontOfSize:sz];
    }
    return [UIFont systemFontOfSize:sz weight:UIFontWeightRegular];
}

- (void)badgeBackground:(UIColor **)bgOut foreground:(UIColor **)fgOut radius:(CGFloat *)radiusOut isDir:(BOOL)isDir isArchive:(BOOL)isArchive isMedia:(BOOL)isMedia selected:(BOOL)selected {
    if (selected) {
        *bgOut = [self primaryColor];
        *fgOut = [self onPrimaryColor];
        *radiusOut = 999.0;
        return;
    }
    if ([self isMaterialYouSkin]) {
        *radiusOut = 13.0;
        if (isDir) { *bgOut = [self primaryContainerColor]; *fgOut = [self onPrimaryContainerColor]; }
        else if (isArchive) { *bgOut = [self tertiaryContainerColor]; *fgOut = [self onTertiaryContainerColor]; }
        else if (isMedia) { *bgOut = [self secondaryContainerColor]; *fgOut = [self onSecondaryContainerColor]; }
        else { *bgOut = [self surfaceContainerHighestColor]; *fgOut = [self onSurfaceVariantColor]; }
    } else {
        *radiusOut = [self resolvedSkin] == EWFSkinIOS7 ? 8.0 : 11.0;
        if (isDir) { *bgOut = [self primaryContainerColor]; *fgOut = [self primaryColor]; }
        else if (isArchive) { *bgOut = [self tertiaryContainerColor]; *fgOut = [UIColor systemOrangeColor]; }
        else if (isMedia) { *bgOut = [self secondaryContainerColor]; *fgOut = [self primaryColor]; }
        else { *bgOut = [self surfaceContainerHighestColor]; *fgOut = [self onSurfaceVariantColor]; }
    }
}

+ (UIImage *)ios6PinstripePatternImage {
    static UIImage *pattern = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        CGSize sz = CGSizeMake(14, 14);
        UIGraphicsBeginImageContextWithOptions(sz, YES, 1.0);
        [EWFHex(0xCBD2D8) setFill];
        UIRectFill(CGRectMake(0, 0, sz.width, sz.height));
        [EWFHex(0xC2C9D0) setFill];
        UIRectFill(CGRectMake(0, 0, 5, sz.height));
        pattern = UIGraphicsGetImageFromCurrentImageContext();
        UIGraphicsEndImageContext();
    });
    return pattern;
}

+ (UIImage *)glossyBarImageWithTop:(UIColor *)top mid1:(UIColor *)m1 mid2:(UIColor *)m2 bottom:(UIColor *)bot height:(CGFloat)h {
    CGSize sz = CGSizeMake(4, MAX(44.0, h));
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    NSArray *colors = @[(id)top.CGColor, (id)m1.CGColor, (id)m2.CGColor, (id)bot.CGColor];
    CGFloat locs[] = {0.0, 0.49, 0.50, 1.0};
    CGGradientRef grad = CGGradientCreateWithColors(cs, (__bridge CFArrayRef)colors, locs);
    CGContextDrawLinearGradient(ctx, grad, CGPointMake(0, 0), CGPointMake(0, sz.height), 0);
    [[UIColor colorWithWhite:1.0 alpha:0.35] setFill];
    UIRectFill(CGRectMake(0, 0, sz.width, 1.0));
    [[UIColor colorWithWhite:0.0 alpha:0.40] setFill];
    UIRectFill(CGRectMake(0, sz.height - 1.0, sz.width, 1.0));
    CGGradientRelease(grad);
    CGColorSpaceRelease(cs);
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return [img resizableImageWithCapInsets:UIEdgeInsetsMake(0, 1, 0, 1)];
}

- (void)applyWindowAppearance:(nullable UIWindow *)window {
    if (!window) return;
    window.tintColor = [self primaryColor];
    if ([self isSkeuomorphicIOS6] || _appearanceMode == EWFAppearanceLight) {
        window.overrideUserInterfaceStyle = UIUserInterfaceStyleLight;
    } else if (_appearanceMode == EWFAppearanceDark) {
        window.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    } else {
        window.overrideUserInterfaceStyle = UIUserInterfaceStyleUnspecified;
    }
}

- (void)applyNavigationBarAppearance:(UINavigationBar *)navBar {
    EWFSkinId s = [self resolvedSkin];
    UINavigationBarAppearance *app = [UINavigationBarAppearance new];

    if (s == EWFSkinIOS6) {
        [app configureWithOpaqueBackground];
        app.backgroundImage = [EWFThemeEngine glossyBarImageWithTop:EWFHex(0x9AB2CE)
                                                                mid1:EWFHex(0x6D8DB4)
                                                                mid2:EWFHex(0x52759E)
                                                              bottom:EWFHex(0x3D5F87)
                                                              height:44];
        app.titleTextAttributes = @{NSForegroundColorAttributeName: [UIColor whiteColor], NSFontAttributeName: [self titleFontOfSize:19]};
        navBar.tintColor = [UIColor whiteColor];
        navBar.prefersLargeTitles = NO;
    } else if (s == EWFSkinLiquidGlass) {
        // Apple HIG: scrolling edge-to-edge detras de la barra sin separador duro
        [app configureWithTransparentBackground];
        app.backgroundEffect = [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemChromeMaterial];
        app.backgroundColor = [self isDarkEffectiveForTraitCollection:navBar.traitCollection]
            ? [UIColor colorWithWhite:0.08 alpha:0.42]
            : [UIColor colorWithWhite:0.98 alpha:0.42];
        app.shadowColor = [UIColor clearColor];
        app.titleTextAttributes = @{NSForegroundColorAttributeName: [self onSurfaceColor], NSFontAttributeName: [self titleFontOfSize:18]};
        app.largeTitleTextAttributes = @{NSForegroundColorAttributeName: [self onSurfaceColor], NSFontAttributeName: [self editorialTitleFontOfSize:32]};
        navBar.tintColor = [self primaryColor];
        navBar.prefersLargeTitles = YES;
    } else if ([self isMaterialYouSkin]) {
        // Material You / M3 Expressive: limpio sin sombra dura, tipografia geometrica
        [app configureWithOpaqueBackground];
        app.backgroundColor = [self surfaceColor];
        app.shadowColor = [UIColor clearColor];
        app.titleTextAttributes = @{NSForegroundColorAttributeName: [self onSurfaceColor], NSFontAttributeName: [self editorialTitleFontOfSize:18]};
        navBar.tintColor = [self primaryColor];
        navBar.prefersLargeTitles = NO;
    } else {
        [app configureWithDefaultBackground];
        app.backgroundColor = [self surfaceColor];
        app.titleTextAttributes = @{NSForegroundColorAttributeName: [self onSurfaceColor], NSFontAttributeName: [self titleFontOfSize:18]};
        app.largeTitleTextAttributes = @{NSForegroundColorAttributeName: [self onSurfaceColor], NSFontAttributeName: [self editorialTitleFontOfSize:31]};
        if (s == EWFSkinIOS7) app.shadowColor = EWFHex(0xC8C7CC);
        navBar.tintColor = [self primaryColor];
        navBar.prefersLargeTitles = [self prefersLargeTitles];
    }

    navBar.standardAppearance = app;
    navBar.scrollEdgeAppearance = app;
    navBar.compactAppearance = app;
}

- (void)applyTabBarAppearance:(UITabBar *)tabBar {
    EWFSkinId s = [self resolvedSkin];
    // Liquid Glass, Material You y M3 Expressive usan EWFCustomTabBarView autentico
    tabBar.hidden = [self usesCustomBottomBar];
    if (tabBar.hidden) return;

    UITabBarAppearance *app = [UITabBarAppearance new];
    if (s == EWFSkinIOS6) {
        [app configureWithOpaqueBackground];
        app.backgroundImage = [EWFThemeEngine glossyBarImageWithTop:EWFHex(0x47494D)
                                                                mid1:EWFHex(0x2D2F33)
                                                                mid2:EWFHex(0x18191B)
                                                              bottom:EWFHex(0x0B0C0D)
                                                              height:49];
        tabBar.tintColor = EWFHex(0x52B8FF);
        tabBar.unselectedItemTintColor = EWFHex(0x9BA3AC);
    } else {
        [app configureWithDefaultBackground];
        app.backgroundColor = [self cardColor];
        tabBar.tintColor = [self primaryColor];
        tabBar.unselectedItemTintColor = [self onSurfaceVariantColor];
    }

    tabBar.standardAppearance = app;
    if (@available(iOS 15.0, *)) tabBar.scrollEdgeAppearance = app;
}

- (void)applyBackgroundToView:(UIView *)view {
    if ([self isSkeuomorphicIOS6]) {
        view.backgroundColor = [UIColor colorWithPatternImage:[EWFThemeEngine ios6PinstripePatternImage]];
    } else {
        view.backgroundColor = [self surfaceColor];
    }
}

- (void)styleCardView:(UIView *)card {
    EWFSkinId s = [self resolvedSkin];
    // Apple HIG: En Liquid Glass las tarjetas de contenido NUNCA llevan material glass, son superficies agrupadas limpias
    card.backgroundColor = [self cardColor];
    card.layer.cornerCurve = kCACornerCurveContinuous;
    card.layer.cornerRadius = [self cardCornerRadius];
    card.layer.borderWidth = [self borderWidth];
    card.layer.borderColor = [self outlineVariantColor].CGColor;

    if (s == EWFSkinIOS6) {
        card.layer.shadowColor = [UIColor blackColor].CGColor;
        card.layer.shadowOpacity = 0.22;
        card.layer.shadowOffset = CGSizeMake(0, 2);
        card.layer.shadowRadius = 4;
    } else if ([self isMaterialYouSkin] || s == EWFSkinIOS7) {
        card.layer.shadowOpacity = 0; // M3 usa contraste tonal entre surface y surfaceContainerLow
    } else {
        card.layer.shadowColor = [UIColor blackColor].CGColor;
        card.layer.shadowOpacity = 0.05;
        card.layer.shadowOffset = CGSizeMake(0, 2);
        card.layer.shadowRadius = 8;
    }
}

- (void)styleButton:(UIButton *)btn primary:(BOOL)primary {
    [self styleButton:btn variant:(primary ? EWFButtonVariantFilled : EWFButtonVariantTonal)];
}

- (void)styleButton:(UIButton *)btn variant:(EWFButtonVariant)variant {
    EWFSkinId s = [self resolvedSkin];
    CGFloat targetR = [self buttonCornerRadius];
    if ([btn isKindOfClass:[EWFPillButton class]]) {
        EWFPillButton *pb = (EWFPillButton *)btn;
        pb.capsuleCorners = (targetR >= 20.0);
        pb.desiredCornerRadius = targetR;
        [pb setNeedsLayout];
    } else {
        CGFloat minDim = MIN(btn.bounds.size.width, btn.bounds.size.height);
        btn.layer.cornerCurve = kCACornerCurveCircular;
        btn.layer.cornerRadius = (minDim > 1.0) ? MIN(targetR, minDim * 0.5) : MIN(targetR, 16.0);
    }
    btn.titleLabel.font = [self sectionFontOfSize:14];
    [self attachSpringPhysicsToControl:btn];

    if (s == EWFSkinIOS6) {
        BOOL pri = (variant == EWFButtonVariantFilled);
        btn.layer.borderWidth = 1.0;
        btn.layer.borderColor = (pri ? EWFHex(0x1A3D6B) : EWFHex(0x8D95A0)).CGColor;
        btn.backgroundColor = pri ? EWFHex(0x2F66AD) : EWFHex(0xEFF2F6);
        [btn setTitleColor:(pri ? [UIColor whiteColor] : EWFHex(0x1D2228)) forState:UIControlStateNormal];
        btn.tintColor = pri ? [UIColor whiteColor] : EWFHex(0x1D2228);
        btn.layer.shadowColor = [UIColor blackColor].CGColor;
        btn.layer.shadowOpacity = 0.25;
        btn.layer.shadowOffset = CGSizeMake(0, 1.5);
        btn.layer.shadowRadius = 2;
        return;
    }

    btn.layer.shadowOpacity = 0;
    if (s == EWFSkinLiquidGlass && (variant == EWFButtonVariantGlass || variant == EWFButtonVariantTonal)) {
        BOOL dark = [self isDarkEffectiveForTraitCollection:btn.traitCollection];
        btn.backgroundColor = dark
            ? [UIColor colorWithWhite:1.0 alpha:0.15]
            : [UIColor colorWithWhite:1.0 alpha:0.78];
        btn.layer.borderWidth = 0.85;
        btn.layer.borderColor = (dark ? [UIColor colorWithWhite:1.0 alpha:0.34] : [UIColor colorWithWhite:1.0 alpha:0.85]).CGColor;
        [btn setTitleColor:[self onSurfaceColor] forState:UIControlStateNormal];
        btn.tintColor = [self primaryColor];
        return;
    }

    switch (variant) {
        case EWFButtonVariantFilled:
            btn.backgroundColor = [self primaryColor];
            [btn setTitleColor:[self onPrimaryColor] forState:UIControlStateNormal];
            btn.tintColor = [self onPrimaryColor];
            btn.layer.borderWidth = 0;
            break;
        case EWFButtonVariantOutlined:
            btn.backgroundColor = [UIColor clearColor];
            [btn setTitleColor:[self primaryColor] forState:UIControlStateNormal];
            btn.tintColor = [self primaryColor];
            btn.layer.borderWidth = 1.0;
            btn.layer.borderColor = [self outlineColor].CGColor;
            break;
        case EWFButtonVariantTonal:
        default:
            btn.backgroundColor = [self primaryContainerColor];
            [btn setTitleColor:[self onPrimaryContainerColor] forState:UIControlStateNormal];
            btn.tintColor = [self onPrimaryContainerColor];
            btn.layer.borderWidth = 0;
            break;
    }
}

- (void)attachSpringPhysicsToControl:(UIControl *)control {
    [control removeTarget:self action:@selector(ewfTouchDown:) forControlEvents:UIControlEventTouchDown | UIControlEventTouchDragEnter];
    [control removeTarget:self action:@selector(ewfTouchUp:) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel | UIControlEventTouchDragExit];
    [control addTarget:self action:@selector(ewfTouchDown:) forControlEvents:UIControlEventTouchDown | UIControlEventTouchDragEnter];
    [control addTarget:self action:@selector(ewfTouchUp:) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel | UIControlEventTouchDragExit];
}

- (void)ewfTouchDown:(UIControl *)sender {
    CGFloat sc = [self isLiquidGlass] ? 1.035 : 0.96;
    [UIView animateWithDuration:0.16 delay:0 options:UIViewAnimationOptionAllowUserInteraction animations:^{
        sender.transform = CGAffineTransformMakeScale(sc, sc);
    } completion:nil];
}

- (void)ewfTouchUp:(UIControl *)sender {
    [UIView animateWithDuration:0.32 delay:0 usingSpringWithDamping:0.65 initialSpringVelocity:0.6 options:UIViewAnimationOptionAllowUserInteraction animations:^{
        sender.transform = CGAffineTransformIdentity;
    } completion:nil];
}

- (NSDictionary<NSString *, id> *)webThemeDictionary {
    EWFSkinId s = [self resolvedSkin];
    NSString *fontStack = [self isMaterialYouSkin]
        ? @"'Google Sans Flex', 'Google Sans', 'Plus Jakarta Sans', 'Avenir Next', system-ui, sans-serif"
        : @"-apple-system, BlinkMacSystemFont, 'SF Pro Rounded', 'SF Pro Text', sans-serif";
    return @{
        @"skin": [EWFThemeEngine slugForSkin:s],
        @"label": [EWFThemeEngine displayNameForSkin:s],
        @"isMaterialYou": @([self isMaterialYouSkin]),
        @"isExpressive": @([self isMaterialExpressive]),
        @"isLiquidGlass": @([self isLiquidGlass]),
        @"isIOS6": @([self isSkeuomorphicIOS6]),
        @"monet": [EWFThemeEngine displayNameForMonet:_monetAccent],
        @"accent": EWFColorToHex([self primaryColor]),
        @"onAccent": EWFColorToHex([self onPrimaryColor]),
        @"accentContainer": EWFColorToHex([self primaryContainerColor]),
        @"onAccentContainer": EWFColorToHex([self onPrimaryContainerColor]),
        @"secondaryContainer": EWFColorToHex([self secondaryContainerColor]),
        @"onSecondaryContainer": EWFColorToHex([self onSecondaryContainerColor]),
        @"bg": EWFColorToHex([self surfaceColor]),
        @"surface": EWFColorToHex([self cardColor]),
        @"surface2": EWFColorToHex([self surfaceContainerHighColor]),
        @"surfaceHighest": EWFColorToHex([self surfaceContainerHighestColor]),
        @"text": EWFColorToHex([self onSurfaceColor]),
        @"muted": EWFColorToHex([self onSurfaceVariantColor]),
        @"border": EWFColorToHex([self outlineVariantColor]),
        @"radius": @([self cardCornerRadius]),
        @"btnRadius": @([self buttonCornerRadius]),
        @"fontStack": fontStack
    };
}

@end
