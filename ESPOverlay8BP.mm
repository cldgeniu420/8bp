#import "ESPOverlay8BP.h"
#import "Config8BP.h"
#import "LicenseCrypto.h"
#import "TargetResolver8BP.h"
#import "Menu8BP.h"
#include "PoolPhysics.h"
#import <QuartzCore/QuartzCore.h>
#include <cmath>
#include <vector>

UIWindow *ActiveKeyWindow8BP(void) {
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (scene.activationState == UISceneActivationStateForegroundActive &&
            [scene isKindOfClass:[UIWindowScene class]]) {
            UIWindowScene *ws = (UIWindowScene *)scene;
            for (UIWindow *w in ws.windows) {
                if (w.isKeyWindow) return w;
            }
            if (ws.windows.firstObject) return ws.windows.firstObject;
        }
    }
    return nil;
}

UIViewController *TopViewController8BP(void) {
    UIViewController *vc = ActiveKeyWindow8BP().rootViewController;
    while (vc.presentedViewController) {
        vc = vc.presentedViewController;
    }
    return vc;
}

static UIColor *PrimaryESPColor8BP(NSInteger preset) {
    switch (preset) {
        case 1: return [UIColor colorWithRed:0.98 green:0.14 blue:0.24 alpha:1.0]; // Apple Pink
        case 2: return [UIColor colorWithRed:0.15 green:0.95 blue:0.45 alpha:1.0]; // Emerald
        case 3: return [UIColor colorWithRed:1.00 green:0.80 blue:0.15 alpha:1.0]; // Gold
        default: return [UIColor colorWithRed:0.00 green:0.92 blue:1.00 alpha:1.0]; // Neon Cyan
    }
}

// Click-through container: only intercepts touches directly on draggable handles or calibration corners.
@interface ClickThroughOverlayView8BP : UIView
@property (nonatomic, strong) NSMutableArray<UIView *> *interactiveViews;
@end

@implementation ClickThroughOverlayView8BP

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = [UIColor clearColor];
        self.opaque = NO;
        _interactiveViews = [NSMutableArray array];
    }
    return self;
}

- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    for (UIView *v in self.interactiveViews) {
        if (v.hidden || v.alpha < 0.05) continue;
        CGPoint local = [v convertPoint:point fromView:self];
        if ([v pointInside:local withEvent:event]) {
            return v;
        }
    }
    return nil; // Pass all other touches directly to 8 Ball Pool
}

@end

@interface ESPOverlayHost8BP ()
@property (nonatomic, strong, nullable) ClickThroughOverlayView8BP *overlayView;
@property (nonatomic, strong) CAShapeLayer *boundsLayer;
@property (nonatomic, strong) CAShapeLayer *pocketsLayer;
@property (nonatomic, strong) CAShapeLayer *cuePathLayer;
@property (nonatomic, strong) CAShapeLayer *objectPathLayer;
@property (nonatomic, strong) CAShapeLayer *tangentLayer;
@property (nonatomic, strong) CAShapeLayer *ghostBallLayer;
@property (nonatomic, strong) CAShapeLayer *bestShotLayer;
@property (nonatomic, strong) UILabel *hudBadge;

// Interactive handles for visual/calibration mode (works on ANY 8BP build without offsets)
@property (nonatomic, strong) UIView *cueHandle;
@property (nonatomic, strong) UIView *aimHandle;
@property (nonatomic, strong) UIView *targetBallHandle;
@property (nonatomic, strong) UIView *calTopLeft;
@property (nonatomic, strong) UIView *calBottomRight;

@property (nonatomic, assign) pool420::Vec2 cueNorm;
@property (nonatomic, assign) pool420::Vec2 aimNorm;
@property (nonatomic, assign) pool420::Vec2 objNorm;
@property (nonatomic, strong, nullable) CADisplayLink *displayLink;
@property (nonatomic, strong, nullable) NSTimer *licenseWatchTimer;
@property (nonatomic, assign) NSInteger watchTickCounter;
@end

@implementation ESPOverlayHost8BP

+ (instancetype)shared {
    static ESPOverlayHost8BP *inst = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        inst = [[ESPOverlayHost8BP alloc] init];
    });
    return inst;
}

- (instancetype)init {
    if ((self = [super init])) {
        _cueNorm = {0.50, 0.50};
        _aimNorm = {1.35, 0.35};
        _objNorm = {1.35, 0.35};
    }
    return self;
}

- (CAShapeLayer *)makeShapeLayerWithColor:(UIColor *)color width:(CGFloat)w dash:(NSArray<NSNumber *> * _Nullable)dash {
    CAShapeLayer *l = [CAShapeLayer layer];
    l.fillColor = [UIColor clearColor].CGColor;
    l.strokeColor = color.CGColor;
    l.lineWidth = w;
    l.lineCap = kCALineCapRound;
    l.lineJoin = kCALineJoinRound;
    if (dash) l.lineDashPattern = dash;
    return l;
}

- (UIView *)makeHandleWithColor:(UIColor *)color size:(CGFloat)sz label:(NSString *)txt action:(SEL)sel {
    UIView *v = [[UIView alloc] initWithFrame:CGRectMake(0, 0, sz, sz)];
    v.layer.cornerRadius = sz * 0.5;
    v.backgroundColor = [color colorWithAlphaComponent:0.28];
    v.layer.borderColor = color.CGColor;
    v.layer.borderWidth = 2.0;

    UILabel *l = [[UILabel alloc] initWithFrame:v.bounds];
    l.text = txt;
    l.font = [UIFont systemFontOfSize:10 weight:UIFontWeightHeavy];
    l.textColor = [UIColor whiteColor];
    l.textAlignment = NSTextAlignmentCenter;
    [v addSubview:l];

    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:sel];
    [v addGestureRecognizer:pan];
    return v;
}

- (void)attachToKeyWindow {
    UIWindow *win = ActiveKeyWindow8BP();
    if (!win) return;

    if (!self.overlayView) {
        ClickThroughOverlayView8BP *ov = [[ClickThroughOverlayView8BP alloc] initWithFrame:win.bounds];
        ov.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;

        self.boundsLayer = [self makeShapeLayerWithColor:[UIColor colorWithWhite:1 alpha:0.35] width:1.5 dash:@[@6, @4]];
        self.pocketsLayer = [self makeShapeLayerWithColor:[UIColor colorWithRed:1 green:0.85 blue:0.2 alpha:0.85] width:2.0 dash:nil];
        self.bestShotLayer = [self makeShapeLayerWithColor:[UIColor colorWithRed:0.2 green:1.0 blue:0.45 alpha:0.85] width:2.2 dash:@[@8, @5]];
        self.cuePathLayer = [self makeShapeLayerWithColor:[UIColor cyanColor] width:2.2 dash:nil];
        self.objectPathLayer = [self makeShapeLayerWithColor:[UIColor systemYellowColor] width:2.2 dash:nil];
        self.tangentLayer = [self makeShapeLayerWithColor:[UIColor colorWithWhite:1 alpha:0.8] width:1.6 dash:@[@4, @4]];
        self.ghostBallLayer = [self makeShapeLayerWithColor:[UIColor whiteColor] width:1.8 dash:nil];

        [ov.layer addSublayer:self.boundsLayer];
        [ov.layer addSublayer:self.pocketsLayer];
        [ov.layer addSublayer:self.bestShotLayer];
        [ov.layer addSublayer:self.cuePathLayer];
        [ov.layer addSublayer:self.objectPathLayer];
        [ov.layer addSublayer:self.tangentLayer];
        [ov.layer addSublayer:self.ghostBallLayer];

        self.hudBadge = [[UILabel alloc] initWithFrame:CGRectMake(14, 14, 290, 26)];
        self.hudBadge.font = [UIFont monospacedSystemFontOfSize:11 weight:UIFontWeightBold];
        self.hudBadge.textColor = [UIColor whiteColor];
        self.hudBadge.backgroundColor = [UIColor colorWithWhite:0 alpha:0.55];
        self.hudBadge.layer.cornerRadius = 10;
        self.hudBadge.clipsToBounds = YES;
        self.hudBadge.textAlignment = NSTextAlignmentCenter;
        [ov addSubview:self.hudBadge];

        self.cueHandle = [self makeHandleWithColor:[UIColor whiteColor] size:32 label:@"C" action:@selector(dragCue:)];
        self.aimHandle = [self makeHandleWithColor:[UIColor cyanColor] size:30 label:@"A" action:@selector(dragAim:)];
        self.targetBallHandle = [self makeHandleWithColor:[UIColor systemYellowColor] size:32 label:@"B" action:@selector(dragObj:)];
        self.calTopLeft = [self makeHandleWithColor:[UIColor systemRedColor] size:34 label:@"TL" action:@selector(dragCalTL:)];
        self.calBottomRight = [self makeHandleWithColor:[UIColor systemRedColor] size:34 label:@"BR" action:@selector(dragCalBR:)];

        for (UIView *h in @[self.cueHandle, self.aimHandle, self.targetBallHandle, self.calTopLeft, self.calBottomRight]) {
            [ov addSubview:h];
            [ov.interactiveViews addObject:h];
        }

        self.overlayView = ov;

        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshOverlay) name:kConfigDidChangeNotification8BP object:nil];
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshOverlay) name:kLicenseDidChangeNotification8BP object:nil];
    }

    if (self.overlayView.superview != win) {
        [win addSubview:self.overlayView];
    }
    [win bringSubviewToFront:self.overlayView];

    if (!self.displayLink) {
        self.displayLink = [CADisplayLink displayLinkWithTarget:self selector:@selector(renderFrame)];
        self.displayLink.preferredFramesPerSecond = 30;
        [self.displayLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    }
    if (!self.licenseWatchTimer) {
        self.licenseWatchTimer = [NSTimer scheduledTimerWithTimeInterval:5.0
                                                                  target:self
                                                                selector:@selector(watchLicenseTick)
                                                                userInfo:nil
                                                                 repeats:YES];
    }
    [self refreshOverlay];
}

- (CGRect)tableScreenRect {
    CGRect bounds = self.overlayView.bounds;
    CGRect n = Config8BP.shared.calibratedTableRectNormalized;
    return CGRectMake(bounds.size.width * n.origin.x,
                      bounds.size.height * n.origin.y,
                      bounds.size.width * n.size.width,
                      bounds.size.height * n.size.height);
}

- (CGPoint)tableToScreen:(pool420::Vec2)pt rect:(CGRect)r {
    return CGPointMake(r.origin.x + (pt.x / 2.0) * r.size.width,
                       r.origin.y + (pt.y / 1.0) * r.size.height);
}

- (pool420::Vec2)screenToTable:(CGPoint)pt rect:(CGRect)r {
    double nx = (r.size.width > 1.0) ? ((pt.x - r.origin.x) / r.size.width) * 2.0 : 1.0;
    double ny = (r.size.height > 1.0) ? ((pt.y - r.origin.y) / r.size.height) * 1.0 : 0.5;
    return {MAX(0.03, MIN(1.97, nx)), MAX(0.03, MIN(0.97, ny))};
}

- (void)dragCue:(UIPanGestureRecognizer *)pan {
    CGRect r = [self tableScreenRect];
    CGPoint p = [pan locationInView:self.overlayView];
    self.cueNorm = [self screenToTable:p rect:r];
    [self renderFrame];
}

- (void)dragAim:(UIPanGestureRecognizer *)pan {
    CGRect r = [self tableScreenRect];
    CGPoint p = [pan locationInView:self.overlayView];
    self.aimNorm = [self screenToTable:p rect:r];
    [self renderFrame];
}

- (void)dragObj:(UIPanGestureRecognizer *)pan {
    CGRect r = [self tableScreenRect];
    CGPoint p = [pan locationInView:self.overlayView];
    self.objNorm = [self screenToTable:p rect:r];
    [self renderFrame];
}

- (void)dragCalTL:(UIPanGestureRecognizer *)pan {
    CGSize sz = self.overlayView.bounds.size;
    if (sz.width < 10 || sz.height < 10) return;
    CGPoint p = [pan locationInView:self.overlayView];
    CGRect cur = Config8BP.shared.calibratedTableRectNormalized;
    CGFloat maxX = CGRectGetMaxX(cur);
    CGFloat maxY = CGRectGetMaxY(cur);
    CGFloat nx = MAX(0.02, MIN(maxX - 0.25, p.x / sz.width));
    CGFloat ny = MAX(0.05, MIN(maxY - 0.25, p.y / sz.height));
    Config8BP.shared.calibratedTableRectNormalized = CGRectMake(nx, ny, maxX - nx, maxY - ny);
}

- (void)dragCalBR:(UIPanGestureRecognizer *)pan {
    CGSize sz = self.overlayView.bounds.size;
    if (sz.width < 10 || sz.height < 10) return;
    CGPoint p = [pan locationInView:self.overlayView];
    CGRect cur = Config8BP.shared.calibratedTableRectNormalized;
    CGFloat nw = MAX(0.25, MIN(0.98 - cur.origin.x, (p.x / sz.width) - cur.origin.x));
    CGFloat nh = MAX(0.25, MIN(0.95 - cur.origin.y, (p.y / sz.height) - cur.origin.y));
    Config8BP.shared.calibratedTableRectNormalized = CGRectMake(cur.origin.x, cur.origin.y, nw, nh);
}

- (void)watchLicenseTick {
    self.watchTickCounter += 1;
    if (self.watchTickCounter % 60 == 0) {
        [LicenseManager8BP.shared refreshTrustedNetworkTimeWithCompletion:nil];
    }
    if (![LicenseManager8BP.shared isUnlocked]) {
        self.overlayView.hidden = YES;
    }
}

- (void)refreshOverlay {
    dispatch_async(dispatch_get_main_queue(), ^{
        [self renderFrame];
    });
}

- (void)renderFrame {
    if (!self.overlayView) return;
    Config8BP *cfg = Config8BP.shared;
    BOOL unlocked = [LicenseManager8BP.shared isUnlocked];

    if (!unlocked || !cfg.espEnabled) {
        self.overlayView.hidden = YES;
        return;
    }
    self.overlayView.hidden = NO;
    self.overlayView.alpha = cfg.overlayOpacity;

    CGRect r = [self tableScreenRect];
    UIColor *primary = PrimaryESPColor8BP(cfg.colorPresetIndex);
    self.cuePathLayer.strokeColor = primary.CGColor;
    self.cuePathLayer.lineWidth = cfg.lineWidth;
    self.objectPathLayer.lineWidth = cfg.lineWidth;

    // Position handles
    BOOL showCal = cfg.calibrationMode;
    BOOL showHandles = cfg.interactiveHandlesEnabled && !showCal;
    self.calTopLeft.hidden = !showCal;
    self.calBottomRight.hidden = !showCal;
    self.calTopLeft.center = r.origin;
    self.calBottomRight.center = CGPointMake(CGRectGetMaxX(r), CGRectGetMaxY(r));

    self.cueHandle.hidden = !showHandles;
    self.aimHandle.hidden = !showHandles;
    self.targetBallHandle.hidden = !showHandles;
    self.cueHandle.center = [self tableToScreen:self.cueNorm rect:r];
    self.aimHandle.center = [self tableToScreen:self.aimNorm rect:r];
    self.targetBallHandle.center = [self tableToScreen:self.objNorm rect:r];

    // Table bounds
    self.boundsLayer.path = (cfg.showTableBounds || showCal)
        ? [UIBezierPath bezierPathWithRect:r].CGPath
        : NULL;

    // Pockets
    pool420::PoolEngine engine;
    if (cfg.showPocketRings) {
        UIBezierPath *pkPath = [UIBezierPath bezierPath];
        for (const auto& pk : engine.spec().pockets()) {
            CGPoint sp = [self tableToScreen:pk rect:r];
            [pkPath moveToPoint:CGPointMake(sp.x + 11, sp.y)];
            [pkPath addArcWithCenter:sp radius:11 startAngle:0 endAngle:M_PI * 2 clockwise:YES];
        }
        self.pocketsLayer.path = pkPath.CGPath;
    } else {
        self.pocketsLayer.path = NULL;
    }

    // Build ball list (manual/visual handle mode when binary offsets are unresolved)
    std::vector<pool420::Ball> balls;
    pool420::Ball target;
    target.id = 1;
    target.pos = self.objNorm;
    target.group = pool420::BallGroup::Solid;
    balls.push_back(target);

    double aimAngle = std::atan2(self.aimNorm.y - self.cueNorm.y, self.aimNorm.x - self.cueNorm.x);
    auto pred = engine.PredictShot(self.cueNorm, aimAngle, balls, (int)cfg.maxCushionBounces, cfg.showObjectRebound ? 1 : 0);

    // Cue guideline
    if (cfg.showGuideline) {
        UIBezierPath *cp = [UIBezierPath bezierPath];
        for (const auto& seg : pred.cuePath) {
            [cp moveToPoint:[self tableToScreen:seg.start rect:r]];
            [cp addLineToPoint:[self tableToScreen:seg.end rect:r]];
        }
        self.cuePathLayer.path = cp.CGPath;
    } else {
        self.cuePathLayer.path = NULL;
    }

    // Ghost ball
    if (cfg.showGhostBall && pred.hitBall) {
        CGPoint gp = [self tableToScreen:pred.ghostBall rect:r];
        CGFloat ballPx = (CGFloat)(engine.spec().ballRadius / 2.0 * r.size.width);
        UIBezierPath *gb = [UIBezierPath bezierPathWithArcCenter:gp radius:MAX(6.0, ballPx) startAngle:0 endAngle:M_PI * 2 clockwise:YES];
        self.ghostBallLayer.path = gb.CGPath;
    } else {
        self.ghostBallLayer.path = NULL;
    }

    // Object ball path
    if (cfg.showObjectTrajectory && pred.hitBall) {
        UIBezierPath *op = [UIBezierPath bezierPath];
        for (const auto& seg : pred.objectPath) {
            [op moveToPoint:[self tableToScreen:seg.start rect:r]];
            [op addLineToPoint:[self tableToScreen:seg.end rect:r]];
        }
        self.objectPathLayer.path = op.CGPath;
    } else {
        self.objectPathLayer.path = NULL;
    }

    // Tangent deflection + scratch warning
    if (cfg.showTangentDeflection && !pred.tangentPath.empty()) {
        UIBezierPath *tp = [UIBezierPath bezierPath];
        for (const auto& seg : pred.tangentPath) {
            [tp moveToPoint:[self tableToScreen:seg.start rect:r]];
            [tp addLineToPoint:[self tableToScreen:seg.end rect:r]];
        }
        self.tangentLayer.strokeColor = (cfg.showScratchWarning && pred.scratchRisk)
            ? [UIColor systemRedColor].CGColor
            : [UIColor colorWithWhite:1 alpha:0.82].CGColor;
        self.tangentLayer.path = tp.CGPath;
    } else {
        self.tangentLayer.path = NULL;
    }

    // Auto-Play Best Shot Solver Overlay
    auto best = engine.FindBestShot(self.cueNorm, balls, (int)cfg.targetGroupFilter, cfg.allowBankShots);
    if (cfg.showBestShotOverlay && best.valid) {
        UIBezierPath *bp = [UIBezierPath bezierPath];
        for (const auto& seg : best.prediction.cuePath) {
            [bp moveToPoint:[self tableToScreen:seg.start rect:r]];
            [bp addLineToPoint:[self tableToScreen:seg.end rect:r]];
        }
        for (const auto& seg : best.prediction.objectPath) {
            [bp moveToPoint:[self tableToScreen:seg.start rect:r]];
            [bp addLineToPoint:[self tableToScreen:seg.end rect:r]];
        }
        self.bestShotLayer.path = bp.CGPath;
    } else {
        self.bestShotLayer.path = NULL;
    }

    // HUD Status Badge
    NSString *modeTag = TargetResolver8BP.shared.memoryOffsetsResolved ? @"MEM" : @"VISUAL";
    if (cfg.showScratchWarning && pred.scratchRisk) {
        self.hudBadge.text = @"⚠ SCRATCH RISK • 420 ESP";
        self.hudBadge.backgroundColor = [[UIColor systemRedColor] colorWithAlphaComponent:0.78];
    } else if (cfg.showPowerGauge && best.valid) {
        int pwrPct = (int)llround(best.recommendedPower * cfg.powerMultiplier * 100.0);
        self.hudBadge.text = [NSString stringWithFormat:@"420 [%@] • Best:%@ • Cut %.0f° • Pwr %d%%",
                              modeTag, best.isBankShot ? @"BANK" : @"DIRECT", best.cutAngleDeg, MIN(100, pwrPct)];
        self.hudBadge.backgroundColor = [UIColor colorWithWhite:0 alpha:0.58];
    } else {
        self.hudBadge.text = [NSString stringWithFormat:@"420 ESP [%@] • 3-Finger 2x Tap = Menu", modeTag];
        self.hudBadge.backgroundColor = [UIColor colorWithWhite:0 alpha:0.55];
    }
    UIEdgeInsets safe = self.overlayView.safeAreaInsets;
    self.hudBadge.frame = CGRectMake(MAX(12.0, safe.left + 8.0), MAX(10.0, safe.top + 4.0), 305.0, 26.0);
}

- (void)presentMenu {
    UIViewController *top = TopViewController8BP();
    if (!top) return;
    if ([top isKindOfClass:[UINavigationController class]]) {
        UINavigationController *nav = (UINavigationController *)top;
        if ([nav.topViewController isKindOfClass:[MenuViewController8BP class]]) return;
    }
    MenuViewController8BP *vc = [[MenuViewController8BP alloc] init];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    nav.modalPresentationStyle = UIModalPresentationPageSheet;
    [top presentViewController:nav animated:YES completion:nil];
}

@end
