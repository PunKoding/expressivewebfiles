#import "EWFSpeedGraphView.h"

@interface EWFSpeedGraphView ()
@property (nonatomic, copy) NSArray<NSNumber *> *rx;
@property (nonatomic, copy) NSArray<NSNumber *> *tx;
@end

@implementation EWFSpeedGraphView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor clearColor];
        self.contentMode = UIViewContentModeRedraw;
    }
    return self;
}

- (void)updateWithRxHistory:(NSArray<NSNumber *> *)rx txHistory:(NSArray<NSNumber *> *)tx {
    _rx = rx ?: @[];
    _tx = tx ?: @[];
    [self setNeedsDisplay];
}

- (void)drawRect:(CGRect)rect {
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (!ctx) return;

    CGFloat w = rect.size.width;
    CGFloat h = rect.size.height;
    if (w <= 4 || h <= 4) return;

    // Grid horizontal suave
    UIColor *gridCol = [UIColor.separatorColor colorWithAlphaComponent:0.35];
    CGContextSetStrokeColorWithColor(ctx, gridCol.CGColor);
    CGContextSetLineWidth(ctx, 0.7);
    for (int i = 1; i <= 3; i++) {
        CGFloat y = h * (i / 4.0);
        CGContextMoveToPoint(ctx, 0, y);
        CGContextAddLineToPoint(ctx, w, y);
    }
    CGContextStrokePath(ctx);

    uint64_t peak = 64 * 1024;
    for (NSNumber *n in _rx) peak = MAX(peak, n.unsignedLongLongValue);
    for (NSNumber *n in _tx) peak = MAX(peak, n.unsignedLongLongValue);

    [self drawSeries:_tx maxVal:peak color:[UIColor colorWithRed:0.0 green:0.41 blue:0.45 alpha:1.0] inCtx:ctx w:w h:h];
    [self drawSeries:_rx maxVal:peak color:[UIColor systemOrangeColor] inCtx:ctx w:w h:h];
}

- (void)drawSeries:(NSArray<NSNumber *> *)arr maxVal:(uint64_t)peak color:(UIColor *)col inCtx:(CGContextRef)ctx w:(CGFloat)w h:(CGFloat)h {
    if (arr.count < 2) return;
    UIBezierPath *line = [UIBezierPath bezierPath];
    UIBezierPath *fill = [UIBezierPath bezierPath];
    NSUInteger count = arr.count;
    for (NSUInteger i = 0; i < count; i++) {
        CGFloat x = w * ((CGFloat)i / (CGFloat)(count - 1));
        double norm = (double)arr[i].unsignedLongLongValue / (double)peak;
        CGFloat y = h - 6.0 - (CGFloat)(norm * (h - 12.0));
        if (i == 0) {
            [line moveToPoint:CGPointMake(x, y)];
            [fill moveToPoint:CGPointMake(x, h)];
            [fill addLineToPoint:CGPointMake(x, y)];
        } else {
            [line addLineToPoint:CGPointMake(x, y)];
            [fill addLineToPoint:CGPointMake(x, y)];
        }
    }
    [fill addLineToPoint:CGPointMake(w, h)];
    [fill closePath];

    [[col colorWithAlphaComponent:0.16] setFill];
    [fill fill];

    [col setStroke];
    line.lineWidth = 2.0;
    [line stroke];
}

@end
