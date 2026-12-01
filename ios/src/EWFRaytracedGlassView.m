#import "EWFRaytracedGlassView.h"
#import "EWFThemeEngine.h"
#import <Metal/Metal.h>
#import <QuartzCore/QuartzCore.h>
#import <CoreMotion/CoreMotion.h>

@interface EWFMotionLightSource () {
    CMMotionManager *_cm;
    simd_float3 _smoothed;
    BOOL _active;
}
@end

@implementation EWFMotionLightSource

+ (instancetype)shared {
    static EWFMotionLightSource *inst = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        inst = [[EWFMotionLightSource alloc] init];
    });
    return inst;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _smoothed = simd_make_float3(0.28f, -0.62f, 0.73f);
        _cm = [[CMMotionManager alloc] init];
        _cm.deviceMotionUpdateInterval = 1.0 / 30.0;
    }
    return self;
}

- (simd_float3)lightDirection { return _smoothed; }

- (void)startIfNeeded {
    if (_active || !_cm.isDeviceMotionAvailable) return;
    _active = YES;
    [_cm startDeviceMotionUpdatesToQueue:[NSOperationQueue mainQueue] withHandler:^(CMDeviceMotion * _Nullable motion, NSError * _Nullable error) {
        if (!motion || error) return;
        CMAcceleration g = motion.gravity;
        simd_float3 target = simd_normalize(simd_make_float3((float)g.x + 0.22f, (float)(-g.y) - 0.35f, 0.86f));
        self->_smoothed = simd_normalize(self->_smoothed * 0.82f + target * 0.18f);
    }];
}

- (void)stop {
    if (!_active) return;
    _active = NO;
    [_cm stopDeviceMotionUpdates];
}

@end

#pragma mark - Metal Liquid Glass Raytracing Shader

typedef struct {
    simd_float2 resolution;
    float time;
    float darkMode;
    simd_float3 lightDir;
    float cornerRadius;
    simd_float4 tintColor;
    float hasBackdrop;
    float clearMode;
    float highlight;
    float pad;
} EWFLiquidGlassUniforms;

static NSString *const kEWFLiquidGlassShader = @""
"#include <metal_stdlib>\n"
"using namespace metal;\n"
"\n"
"struct GlassUniforms {\n"
"    float2 resolution;\n"
"    float time;\n"
"    float darkMode;\n"
"    float3 lightDir;\n"
"    float cornerRadius;\n"
"    float4 tintColor;\n"
"    float hasBackdrop;\n"
"    float clearMode;\n"
"    float highlight;\n"
"    float pad;\n"
"};\n"
"\n"
"struct VOut {\n"
"    float4 position [[position]];\n"
"    float2 uv;\n"
"};\n"
"\n"
"vertex VOut glass_vert(uint vid [[vertex_id]]) {\n"
"    float2 pos[4] = { float2(-1.0, -1.0), float2(1.0, -1.0), float2(-1.0, 1.0), float2(1.0, 1.0) };\n"
"    VOut o;\n"
"    o.position = float4(pos[vid], 0.0, 1.0);\n"
"    o.uv = float2(pos[vid].x * 0.5 + 0.5, 0.5 - pos[vid].y * 0.5);\n"
"    return o;\n"
"}\n"
"\n"
"float sdRoundedBox(float2 p, float2 b, float r) {\n"
"    float2 q = abs(p) - b + r;\n"
"    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;\n"
"}\n"
"\n"
"float3 sampleBlurredBackdrop(texture2d<float> tex, float2 uv, float spread) {\n"
"    constexpr sampler s(coord::normalized, address::clamp_to_edge, filter::linear);\n"
"    float3 c = tex.sample(s, uv).rgb * 0.28;\n"
"    c += tex.sample(s, uv + float2(spread, 0.0)).rgb * 0.12;\n"
"    c += tex.sample(s, uv - float2(spread, 0.0)).rgb * 0.12;\n"
"    c += tex.sample(s, uv + float2(0.0, spread * 1.4)).rgb * 0.12;\n"
"    c += tex.sample(s, uv - float2(0.0, spread * 1.4)).rgb * 0.12;\n"
"    c += tex.sample(s, uv + float2(spread * 0.8, spread)).rgb * 0.06;\n"
"    c += tex.sample(s, uv - float2(spread * 0.8, spread)).rgb * 0.06;\n"
"    c += tex.sample(s, uv + float2(-spread * 0.8, spread)).rgb * 0.06;\n"
"    c += tex.sample(s, uv + float2(spread * 0.8, -spread)).rgb * 0.06;\n"
"    return c;\n"
"}\n"
"\n"
"fragment float4 glass_frag(VOut in [[stage_in]],\n"
"                           constant GlassUniforms &u [[buffer(0)]],\n"
"                           texture2d<float> bgTex [[texture(0)]]) {\n"
"    float2 res = max(u.resolution, float2(1.0));\n"
"    float2 px = (in.uv - 0.5) * res;\n"
"    float2 halfSize = res * 0.5 - 1.0;\n"
"    float r = min(u.cornerRadius, min(halfSize.x, halfSize.y));\n"
"    float dist = sdRoundedBox(px, halfSize, r);\n"
"    if (dist > 1.5) return float4(0.0);\n"
"\n"
"    // Normal 3D del menisco optico en los bordes + concavidad lensing suave en el centro\n"
"    float edgeWidth = clamp(r * 0.72, 12.0, 26.0);\n"
"    float rimDepth = clamp(-dist / edgeWidth, 0.0, 1.0);\n"
"    float2 eps = float2(1.0, 0.0);\n"
"    float gx = sdRoundedBox(px + eps.xy, halfSize, r) - sdRoundedBox(px - eps.xy, halfSize, r);\n"
"    float gy = sdRoundedBox(px + eps.yx, halfSize, r) - sdRoundedBox(px - eps.yx, halfSize, r);\n"
"    float2 grad = normalize(float2(gx, gy) + 1e-4);\n"
"    float curve = pow(1.0 - rimDepth, 2.2) * 0.78;\n"
"    float3 N = normalize(float3(grad.x * curve, grad.y * curve, 1.0));\n"
"    float3 V = float3(0.0, 0.0, 1.0);\n"
"    float3 L = normalize(u.lightDir);\n"
"\n"
"    // Trazado de rayos Snell con dispersion cromatica RGB real sobre el backdrop\n"
"    float3 refrR = refract(-V, N, 1.0 / 1.46);\n"
"    float3 refrG = refract(-V, N, 1.0 / 1.50);\n"
"    float3 refrB = refract(-V, N, 1.0 / 1.55);\n"
"    float lensScale = mix(0.036, 0.062, curve);\n"
"    float blurSpread = (u.clearMode > 0.5) ? 0.004 : 0.014;\n"
"\n"
"    float3 baseCol;\n"
"    if (u.hasBackdrop > 0.5) {\n"
"        float2 uvCenter = (in.uv - 0.5) * 0.96 + 0.5;\n"
"        float sr = sampleBlurredBackdrop(bgTex, uvCenter + refrR.xy * lensScale, blurSpread).r;\n"
"        float sg = sampleBlurredBackdrop(bgTex, uvCenter + refrG.xy * lensScale, blurSpread).g;\n"
"        float sb = sampleBlurredBackdrop(bgTex, uvCenter + refrB.xy * lensScale, blurSpread).b;\n"
"        baseCol = float3(sr, sg, sb);\n"
"    } else {\n"
"        baseCol = u.darkMode > 0.5 ? float3(0.10, 0.13, 0.18) : float3(0.92, 0.95, 0.99);\n"
"    }\n"
"\n"
"    // Material adapta saturacion/tinte segun Apple HIG Regular vs Clear\n"
"    float3 adaptiveTint = u.darkMode > 0.5 ? float3(0.11, 0.13, 0.17) : float3(0.97, 0.98, 1.0);\n"
"    float glassMix = (u.clearMode > 0.5) ? 0.18 : 0.42;\n"
"    float3 glassBody = mix(baseCol, adaptiveTint, glassMix);\n"
"    if (u.tintColor.a > 0.01) {\n"
"        glassBody = mix(glassBody, u.tintColor.rgb, u.tintColor.a * 0.24);\n"
"    }\n"
"\n"
"    // Fresnel-Schlick + Especular Blinn-Phong movil + Realce interactivo\n"
"    float cosTheta = clamp(dot(N, V), 0.0, 1.0);\n"
"    float fresnel = 0.04 + 0.96 * pow(1.0 - cosTheta, 3.6);\n"
"    float3 H = normalize(L + V);\n"
"    float spec = pow(clamp(dot(N, H), 0.0, 1.0), 38.0) * (0.48 + u.highlight * 0.45);\n"
"    float rimGlow = smoothstep(2.6, 0.0, abs(dist + 0.9)) * (0.42 + 0.28 * max(0.0, dot(grad, L.xy)));\n"
"    float sheen = clamp(spec + fresnel * 0.34 + rimGlow + u.highlight * 0.18, 0.0, 0.85);\n"
"\n"
"    float3 finalRgb = clamp(glassBody + float3(sheen), 0.0, 1.0);\n"
"    float aa = 1.0 - smoothstep(-0.6, 1.0, dist);\n"
"    return float4(finalRgb * aa, aa);\n"
"}\n";

@interface EWFRaytracedGlassView () {
    id<MTLDevice> _device;
    id<MTLCommandQueue> _queue;
    id<MTLRenderPipelineState> _pipeline;
    id<MTLTexture> _bgTex;
    uint32_t _texW;
    uint32_t _texH;
    CADisplayLink *_displayLink;
    CFTimeInterval _startTime;
    NSUInteger _frameCount;
    BOOL _bgPaused;
    BOOL _forceBackdropDirty;
}
@end

@implementation EWFRaytracedGlassView

+ (Class)layerClass {
    return MTLCreateSystemDefaultDevice() ? [CAMetalLayer class] : [CALayer class];
}

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _glassCornerRadius = 28.0;
        _startTime = CACurrentMediaTime();
        _forceBackdropDirty = YES;
        self.userInteractionEnabled = NO;
        self.backgroundColor = [UIColor clearColor];
        [self setupMetal];

        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(appDidEnterBg) name:UIApplicationDidEnterBackgroundNotification object:nil];
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(appWillEnterFg) name:UIApplicationWillEnterForegroundNotification object:nil];
    }
    return self;
}

- (void)dealloc {
    [_displayLink invalidate];
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)setupMetal {
    if (![self.layer isKindOfClass:[CAMetalLayer class]]) return;
    _device = MTLCreateSystemDefaultDevice();
    if (!_device) return;

    CAMetalLayer *ml = (CAMetalLayer *)self.layer;
    ml.device = _device;
    ml.pixelFormat = MTLPixelFormatBGRA8Unorm;
    ml.framebufferOnly = YES;
    ml.opaque = NO;

    _queue = [_device newCommandQueue];
    NSError *err = nil;
    id<MTLLibrary> lib = [_device newLibraryWithSource:kEWFLiquidGlassShader options:nil error:&err];
    if (!lib || err) { _device = nil; return; }

    MTLRenderPipelineDescriptor *desc = [MTLRenderPipelineDescriptor new];
    desc.vertexFunction = [lib newFunctionWithName:@"glass_vert"];
    desc.fragmentFunction = [lib newFunctionWithName:@"glass_frag"];
    desc.colorAttachments[0].pixelFormat = ml.pixelFormat;
    desc.colorAttachments[0].blendingEnabled = YES;
    desc.colorAttachments[0].sourceRGBBlendFactor = MTLBlendFactorOne;
    desc.colorAttachments[0].destinationRGBBlendFactor = MTLBlendFactorOneMinusSourceAlpha;
    desc.colorAttachments[0].sourceAlphaBlendFactor = MTLBlendFactorOne;
    desc.colorAttachments[0].destinationAlphaBlendFactor = MTLBlendFactorOneMinusSourceAlpha;

    _pipeline = [_device newRenderPipelineStateWithDescriptor:desc error:&err];
    if (err) _pipeline = nil;

    // Textura placeholder 2x2 para que bgTex nunca sea nulo en shader
    MTLTextureDescriptor *td = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm width:2 height:2 mipmapped:NO];
    _bgTex = [_device newTextureWithDescriptor:td];
    _texW = 2; _texH = 2;
}

- (void)pulseInteractionHighlight {
    _interactionHighlight = 1.0;
}

- (void)invalidateBackdropNow {
    _forceBackdropDirty = YES;
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    _forceBackdropDirty = YES;
    [self updateRenderLoopState];
}

- (void)setHidden:(BOOL)hidden {
    [super setHidden:hidden];
    if (!hidden) _forceBackdropDirty = YES;
    [self updateRenderLoopState];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    _forceBackdropDirty = YES;
    if ([self.layer isKindOfClass:[CAMetalLayer class]]) {
        CGFloat scale = self.window.screen.scale ?: [UIScreen mainScreen].scale;
        CAMetalLayer *ml = (CAMetalLayer *)self.layer;
        ml.contentsScale = scale;
        ml.drawableSize = CGSizeMake(MAX(1.0, self.bounds.size.width * scale),
                                     MAX(1.0, self.bounds.size.height * scale));
    }
}

- (void)appDidEnterBg { _bgPaused = YES; [self updateRenderLoopState]; }
- (void)appWillEnterFg { _bgPaused = NO; _forceBackdropDirty = YES; [self updateRenderLoopState]; }

- (void)updateRenderLoopState {
    BOOL shouldRun = (self.window != nil && !self.hidden && !_bgPaused && _pipeline != nil);
    if (shouldRun) {
        [[EWFMotionLightSource shared] startIfNeeded];
        if (!_displayLink) {
            _displayLink = [CADisplayLink displayLinkWithTarget:self selector:@selector(renderFrame)];
            _displayLink.preferredFramesPerSecond = 30;
            [_displayLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
        }
    } else {
        [_displayLink invalidate];
        _displayLink = nil;
    }
}

- (BOOL)refreshBackdropTexture {
    UIView *src = self.backdropSourceView;
    if (!src || !self.window || src.window != self.window) return NO;
    CGRect bounds = self.bounds;
    if (bounds.size.width < 8 || bounds.size.height < 8) return NO;

    CGFloat capScale = 0.5;
    uint32_t w = (uint32_t)MAX(4, llround(bounds.size.width * capScale));
    uint32_t h = (uint32_t)MAX(4, llround(bounds.size.height * capScale));

    if (!_bgTex || _texW != w || _texH != h) {
        MTLTextureDescriptor *td = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm width:w height:h mipmapped:NO];
        td.usage = MTLTextureUsageShaderRead;
        _bgTex = [_device newTextureWithDescriptor:td];
        _texW = w;
        _texH = h;
    }

    CGRect rectInSrc = [self convertRect:bounds toView:src];
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(NULL, w, h, 8, w * 4, cs,
                                             kCGBitmapByteOrder32Little | kCGImageAlphaPremultipliedFirst);
    CGColorSpaceRelease(cs);
    if (!ctx) return NO;

    UIColor *bg = [[EWFThemeEngine shared] surfaceColor];
    CGContextSetFillColorWithColor(ctx, [bg resolvedColorWithTraitCollection:self.traitCollection].CGColor);
    CGContextFillRect(ctx, CGRectMake(0, 0, w, h));

    CGContextSaveGState(ctx);
    CGContextTranslateCTM(ctx, 0, h);
    CGContextScaleCTM(ctx, capScale, -capScale);
    CGContextTranslateCTM(ctx, -rectInSrc.origin.x, -rectInSrc.origin.y);
    [src.layer renderInContext:ctx];
    CGContextRestoreGState(ctx);

    void *pixels = CGBitmapContextGetData(ctx);
    if (pixels) {
        [_bgTex replaceRegion:MTLRegionMake2D(0, 0, w, h) mipmapLevel:0 withBytes:pixels bytesPerRow:w * 4];
    }
    CGContextRelease(ctx);
    return YES;
}

- (void)renderFrame {
    if (!_pipeline || ![self.layer isKindOfClass:[CAMetalLayer class]]) return;
    if (self.bounds.size.width < 4 || self.bounds.size.height < 4) return;

    if (_interactionHighlight > 0.005) {
        _interactionHighlight *= 0.86;
    } else {
        _interactionHighlight = 0.0;
    }

    _frameCount++;
    BOOL hasTex = NO;
    if (self.backdropSourceView != nil) {
        if (_forceBackdropDirty || (_frameCount % 2 == 0)) {
            hasTex = [self refreshBackdropTexture];
            _forceBackdropDirty = NO;
        } else {
            hasTex = (_texW > 4);
        }
    }

    CAMetalLayer *ml = (CAMetalLayer *)self.layer;
    id<CAMetalDrawable> drawable = [ml nextDrawable];
    if (!drawable) return;

    EWFLiquidGlassUniforms u;
    CGFloat scale = ml.contentsScale > 0 ? ml.contentsScale : 2.0;
    u.resolution = simd_make_float2((float)(self.bounds.size.width * scale), (float)(self.bounds.size.height * scale));
    u.time = (float)(CACurrentMediaTime() - _startTime);
    u.darkMode = [[EWFThemeEngine shared] isDarkEffectiveForTraitCollection:self.traitCollection] ? 1.0f : 0.0f;
    u.lightDir = [EWFMotionLightSource shared].lightDirection;
    u.cornerRadius = (float)(self.glassCornerRadius * scale);
    u.hasBackdrop = hasTex ? 1.0f : 0.0f;
    u.clearMode = self.clearVariant ? 1.0f : 0.0f;
    u.highlight = (float)_interactionHighlight;
    u.pad = 0.0f;

    if (self.tintColorOverride) {
        CGFloat r = 0, g = 0.5, b = 1, a = 0;
        [[self.tintColorOverride resolvedColorWithTraitCollection:self.traitCollection] getRed:&r green:&g blue:&b alpha:&a];
        u.tintColor = simd_make_float4((float)r, (float)g, (float)b, (float)a);
    } else {
        u.tintColor = simd_make_float4(0, 0, 0, 0);
    }

    MTLRenderPassDescriptor *rpd = [MTLRenderPassDescriptor renderPassDescriptor];
    rpd.colorAttachments[0].texture = drawable.texture;
    rpd.colorAttachments[0].loadAction = MTLLoadActionClear;
    rpd.colorAttachments[0].storeAction = MTLStoreActionStore;
    rpd.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0);

    id<MTLCommandBuffer> cb = [_queue commandBuffer];
    id<MTLRenderCommandEncoder> enc = [cb renderCommandEncoderWithDescriptor:rpd];
    [enc setRenderPipelineState:_pipeline];
    [enc setFragmentBytes:&u length:sizeof(u) atIndex:0];
    [enc setFragmentTexture:_bgTex atIndex:0];
    [enc drawPrimitives:MTLPrimitiveTypeTriangleStrip vertexStart:0 vertexCount:4];
    [enc endEncoding];
    [cb presentDrawable:drawable];
    [cb commit];
}

@end
