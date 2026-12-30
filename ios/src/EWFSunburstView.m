#import "EWFSunburstView.h"
#import "EWFI18n.h"
#import "EWFThemeEngine.h"

@interface EWFSunburstArc : NSObject
@property (nonatomic, assign) CGFloat startAngle;
@property (nonatomic, assign) CGFloat endAngle;
@property (nonatomic, assign) CGFloat innerR;
@property (nonatomic, assign) CGFloat outerR;
@property (nonatomic, strong) UIColor *color;
@property (nonatomic, strong) NSDictionary *node;
@end
@implementation EWFSunburstArc
@end

@interface EWFSunburstView ()
@property (nonatomic, assign) uint64_t total;
@property (nonatomic, copy) NSString *centerTitle;
@property (nonatomic, strong) NSMutableArray<EWFSunburstArc *> *arcs;
@property (nonatomic, strong) NSMutableArray<NSDictionary *> *historyStack;
@property (nonatomic, assign) CGFloat centerTapR;
@end

@implementation EWFSunburstView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor clearColor];
        self.contentMode = UIViewContentModeRedraw;
        _arcs = [NSMutableArray array];
        _historyStack = [NSMutableArray array];
        UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleTap:)];
        [self addGestureRecognizer:tap];
    }
    return self;
}

- (BOOL)canGoBack {
    return _historyStack.count > 1;
}

- (void)goBack {
    if (_historyStack.count <= 1) return;
    [_historyStack removeLastObject];
    NSDictionary *prev = _historyStack.lastObject;
    [self renderLevelTotal:[prev[@"total"] unsignedLongLongValue]
                  children:prev[@"children"]
               centerTitle:prev[@"title"]];
    if (self.onDrillLevelChanged) self.onDrillLevelChanged();
    if (self.onDrillNode) {
        id n = prev[@"node"];
        self.onDrillNode([n isKindOfClass:[NSDictionary class]] ? (NSDictionary *)n : nil);
    }
}

- (void)drillIntoNode:(NSDictionary<NSString *, id> *)node {
    if (!node) return;
    NSArray *children = node[@"children"];
    if (children.count == 0) return;
    uint64_t sz = [node[@"size"] unsignedLongLongValue];
    NSString *title = node[@"name"] ?: @"";
    [_historyStack addObject:@{
        @"total": @(sz),
        @"children": children,
        @"title": title,
        @"node": node
    }];
    [self renderLevelTotal:sz children:children centerTitle:title];
    if (self.onDrillLevelChanged) self.onDrillLevelChanged();
    if (self.onDrillNode) self.onDrillNode(node);
}

- (void)updateWithTotal:(uint64_t)total children:(NSArray<NSDictionary<NSString *, id> *> *)children centerTitle:(NSString *)title {
    [_historyStack removeAllObjects];
    [_historyStack addObject:@{
        @"total": @(total),
        @"children": children ?: @[],
        @"title": title ?: @""
    }];
    [self renderLevelTotal:total children:children centerTitle:title];
}

- (void)renderLevelTotal:(uint64_t)total children:(NSArray<NSDictionary<NSString *, id> *> *)children centerTitle:(NSString *)title {
    _total = MAX(1ULL, total);
    _centerTitle = title ?: @"";
    [_arcs removeAllObjects];

    UIColor *acc = [[EWFThemeEngine shared] accentColor];
    NSArray<UIColor *> *palette = @[
        acc,
        [UIColor colorWithRed:0.06 green:0.58 blue:0.65 alpha:1.0],
        [UIColor colorWithRed:0.15 green:0.65 blue:0.60 alpha:1.0],
        [UIColor colorWithRed:0.36 green:0.42 blue:0.75 alpha:1.0],
        [UIColor colorWithRed:0.67 green:0.28 blue:0.74 alpha:1.0],
        [UIColor colorWithRed:0.96 green:0.55 blue:0.18 alpha:1.0],
        [UIColor colorWithRed:0.89 green:0.31 blue:0.31 alpha:1.0],
        [UIColor colorWithRed:0.30 green:0.69 blue:0.31 alpha:1.0]
    ];

    CGFloat side = MIN(self.bounds.size.width > 20 ? self.bounds.size.width : 240.0,
                       self.bounds.size.height > 20 ? self.bounds.size.height : 240.0);
    CGFloat r1 = side * 0.22;
    _centerTapR = r1;
    CGFloat r2 = side * 0.36;
    CGFloat r3 = side * 0.47;

    CGFloat angle = -M_PI_2;
    NSUInteger idx = 0;
    for (NSDictionary *node in children) {
        uint64_t sz = [node[@"size"] unsignedLongLongValue];
        if (sz == 0) continue;
        CGFloat sweep = MAX(0.06, ((double)sz / (double)_total) * (M_PI * 2.0));
        UIColor *col = palette[idx % palette.count];
        EWFSunburstArc *arc = [EWFSunburstArc new];
        arc.startAngle = angle;
        arc.endAngle = angle + sweep;
        arc.innerR = r1;
        arc.outerR = r2;
        arc.color = col;
        arc.node = node;
        [_arcs addObject:arc];

        NSArray *sub = node[@"children"];
        if (sub.count > 0) {
            CGFloat sa = angle;
            for (NSDictionary *child in sub) {
                uint64_t csz = [child[@"size"] unsignedLongLongValue];
                if (csz == 0) continue;
                CGFloat csweep = MAX(0.03, ((double)csz / (double)sz) * sweep);
                EWFSunburstArc *carc = [EWFSunburstArc new];
                carc.startAngle = sa;
                carc.endAngle = MIN(angle + sweep, sa + csweep);
                carc.innerR = r2 + 3.0;
                carc.outerR = r3;
                carc.color = [col colorWithAlphaComponent:0.68];
                carc.node = child;
                [_arcs addObject:carc];
                sa += csweep;
            }
        }
        angle += sweep;
        idx++;
    }
    [self setNeedsDisplay];
}

- (void)drawRect:(CGRect)rect {
    EWFThemeEngine *t = [EWFThemeEngine shared];
    CGPoint center = CGPointMake(CGRectGetMidX(rect), CGRectGetMidY(rect));
    for (EWFSunburstArc *arc in _arcs) {
        UIBezierPath *p = [UIBezierPath bezierPath];
        [p addArcWithCenter:center radius:arc.outerR startAngle:arc.startAngle endAngle:arc.endAngle clockwise:YES];
        [p addArcWithCenter:center radius:arc.innerR startAngle:arc.endAngle endAngle:arc.startAngle clockwise:NO];
        [p closePath];
        [arc.color setFill];
        [p fill];
        [[t cardColor] setStroke];
        p.lineWidth = 1.5;
        [p stroke];
    }

    NSString *bytesTxt = (_total <= 1 && _arcs.count == 0) ? @"0 B" : [EWFI18n formatBytes:_total];
    NSString *topTxt = self.canGoBack ? [NSString stringWithFormat:@"← %@", _centerTitle] : _centerTitle;
    NSDictionary *titleAttr = @{
        NSFontAttributeName: [t captionFontOfSize:11],
        NSForegroundColorAttributeName: [t secondaryTextColor]
    };
    NSDictionary *valAttr = @{
        NSFontAttributeName: [t titleFontOfSize:15],
        NSForegroundColorAttributeName: [t textColor]
    };
    CGSize ts = [topTxt sizeWithAttributes:titleAttr];
    CGSize vs = [bytesTxt sizeWithAttributes:valAttr];
    [topTxt drawAtPoint:CGPointMake(center.x - ts.width / 2.0, center.y - 16.0) withAttributes:titleAttr];
    [bytesTxt drawAtPoint:CGPointMake(center.x - vs.width / 2.0, center.y) withAttributes:valAttr];
}

- (void)handleTap:(UITapGestureRecognizer *)gr {
    CGPoint pt = [gr locationInView:self];
    CGPoint c = CGPointMake(CGRectGetMidX(self.bounds), CGRectGetMidY(self.bounds));
    CGFloat dx = pt.x - c.x, dy = pt.y - c.y;
    CGFloat r = hypot(dx, dy);

    if (r < _centerTapR && self.canGoBack) {
        [self goBack];
        return;
    }

    CGFloat a = atan2(dy, dx);
    if (a < -M_PI_2) a += M_PI * 2.0;

    for (EWFSunburstArc *arc in _arcs) {
        if (r >= arc.innerR && r <= arc.outerR && a >= arc.startAngle && a <= arc.endAngle) {
            NSArray *children = arc.node[@"children"];
            if (children.count > 0) {
                [self drillIntoNode:arc.node];
            } else if (self.onSelectSegment) {
                self.onSelectSegment(arc.node);
            }
            break;
        }
    }
}

@end
