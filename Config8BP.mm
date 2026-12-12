#import "Config8BP.h"

NSNotificationName const kConfigDidChangeNotification8BP = @"com.8bp420.config.changed";
static NSString * const kPref8BP = @"com.8bp420.cfg.";

@implementation Config8BP

+ (instancetype)shared {
    static Config8BP *inst = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        inst = [[Config8BP alloc] init];
    });
    return inst;
}

- (NSString *)pk:(NSString *)k { return [kPref8BP stringByAppendingString:k]; }

- (BOOL)b:(NSString *)k def:(BOOL)d {
    id v = [[NSUserDefaults standardUserDefaults] objectForKey:[self pk:k]];
    return [v isKindOfClass:[NSNumber class]] ? [v boolValue] : d;
}
- (void)setB:(BOOL)v k:(NSString *)k {
    [[NSUserDefaults standardUserDefaults] setBool:v forKey:[self pk:k]];
    [[NSNotificationCenter defaultCenter] postNotificationName:kConfigDidChangeNotification8BP object:k];
}

- (NSInteger)i:(NSString *)k def:(NSInteger)d {
    id v = [[NSUserDefaults standardUserDefaults] objectForKey:[self pk:k]];
    return [v isKindOfClass:[NSNumber class]] ? [v integerValue] : d;
}
- (void)setI:(NSInteger)v k:(NSString *)k {
    [[NSUserDefaults standardUserDefaults] setInteger:v forKey:[self pk:k]];
    [[NSNotificationCenter defaultCenter] postNotificationName:kConfigDidChangeNotification8BP object:k];
}

- (float)f:(NSString *)k def:(float)d {
    id v = [[NSUserDefaults standardUserDefaults] objectForKey:[self pk:k]];
    return [v isKindOfClass:[NSNumber class]] ? [v floatValue] : d;
}
- (void)setF:(float)v k:(NSString *)k {
    [[NSUserDefaults standardUserDefaults] setFloat:v forKey:[self pk:k]];
    [[NSNotificationCenter defaultCenter] postNotificationName:kConfigDidChangeNotification8BP object:k];
}

- (BOOL)espEnabled { return [self b:@"espEnabled" def:YES]; }
- (void)setEspEnabled:(BOOL)v { [self setB:v k:@"espEnabled"]; }

- (BOOL)showGuideline { return [self b:@"showGuideline" def:YES]; }
- (void)setShowGuideline:(BOOL)v { [self setB:v k:@"showGuideline"]; }

- (NSInteger)maxCushionBounces { return MAX(1, MIN(4, [self i:@"maxCushionBounces" def:3])); }
- (void)setMaxCushionBounces:(NSInteger)v { [self setI:MAX(1, MIN(4, v)) k:@"maxCushionBounces"]; }

- (BOOL)showGhostBall { return [self b:@"showGhostBall" def:YES]; }
- (void)setShowGhostBall:(BOOL)v { [self setB:v k:@"showGhostBall"]; }

- (BOOL)showObjectTrajectory { return [self b:@"showObjectTrajectory" def:YES]; }
- (void)setShowObjectTrajectory:(BOOL)v { [self setB:v k:@"showObjectTrajectory"]; }

- (BOOL)showObjectRebound { return [self b:@"showObjectRebound" def:YES]; }
- (void)setShowObjectRebound:(BOOL)v { [self setB:v k:@"showObjectRebound"]; }

- (BOOL)showTangentDeflection { return [self b:@"showTangentDeflection" def:YES]; }
- (void)setShowTangentDeflection:(BOOL)v { [self setB:v k:@"showTangentDeflection"]; }

- (BOOL)showScratchWarning { return [self b:@"showScratchWarning" def:YES]; }
- (void)setShowScratchWarning:(BOOL)v { [self setB:v k:@"showScratchWarning"]; }

- (BOOL)showPocketRings { return [self b:@"showPocketRings" def:YES]; }
- (void)setShowPocketRings:(BOOL)v { [self setB:v k:@"showPocketRings"]; }

- (BOOL)showBestShotOverlay { return [self b:@"showBestShotOverlay" def:YES]; }
- (void)setShowBestShotOverlay:(BOOL)v { [self setB:v k:@"showBestShotOverlay"]; }

- (BOOL)showPowerGauge { return [self b:@"showPowerGauge" def:YES]; }
- (void)setShowPowerGauge:(BOOL)v { [self setB:v k:@"showPowerGauge"]; }

- (BOOL)showTableBounds { return [self b:@"showTableBounds" def:YES]; }
- (void)setShowTableBounds:(BOOL)v { [self setB:v k:@"showTableBounds"]; }

- (float)lineWidth { return [self f:@"lineWidth" def:2.2f]; }
- (void)setLineWidth:(float)v { [self setF:MAX(1.0f, MIN(5.0f, v)) k:@"lineWidth"]; }

- (float)overlayOpacity { return [self f:@"overlayOpacity" def:0.92f]; }
- (void)setOverlayOpacity:(float)v { [self setF:MAX(0.25f, MIN(1.0f, v)) k:@"overlayOpacity"]; }

- (NSInteger)colorPresetIndex { return [self i:@"colorPresetIndex" def:0]; }
- (void)setColorPresetIndex:(NSInteger)v { [self setI:v % 4 k:@"colorPresetIndex"]; }

- (BOOL)autoPlayEnabled { return [self b:@"autoPlayEnabled" def:NO]; }
- (void)setAutoPlayEnabled:(BOOL)v { [self setB:v k:@"autoPlayEnabled"]; }

- (BOOL)allowBankShots { return [self b:@"allowBankShots" def:YES]; }
- (void)setAllowBankShots:(BOOL)v { [self setB:v k:@"allowBankShots"]; }

- (NSInteger)targetGroupFilter { return [self i:@"targetGroupFilter" def:-1]; }
- (void)setTargetGroupFilter:(NSInteger)v { [self setI:v k:@"targetGroupFilter"]; }

- (float)humanizeDelaySec { return [self f:@"humanizeDelaySec" def:0.85f]; }
- (void)setHumanizeDelaySec:(float)v { [self setF:MAX(0.25f, MIN(2.5f, v)) k:@"humanizeDelaySec"]; }

- (float)powerMultiplier { return [self f:@"powerMultiplier" def:1.0f]; }
- (void)setPowerMultiplier:(float)v { [self setF:MAX(0.75f, MIN(1.25f, v)) k:@"powerMultiplier"]; }

- (BOOL)calibrationMode { return [self b:@"calibrationMode" def:NO]; }
- (void)setCalibrationMode:(BOOL)v { [self setB:v k:@"calibrationMode"]; }

- (BOOL)interactiveHandlesEnabled { return [self b:@"interactiveHandlesEnabled" def:YES]; }
- (void)setInteractiveHandlesEnabled:(BOOL)v { [self setB:v k:@"interactiveHandlesEnabled"]; }

- (CGRect)calibratedTableRectNormalized {
    NSString *s = [[NSUserDefaults standardUserDefaults] stringForKey:[self pk:@"tableRect"]];
    if (s.length > 0) {
        CGRect r = CGRectFromString(s);
        if (r.size.width > 0.2 && r.size.height > 0.2) return r;
    }
    // Default landscape 8 Ball Pool playing surface proportions (user can refine with Calibrate Table)
    return CGRectMake(0.13, 0.22, 0.74, 0.64);
}

- (void)setCalibratedTableRectNormalized:(CGRect)rect {
    CGRect clamped = CGRectMake(MAX(0.02, MIN(0.7, rect.origin.x)),
                                MAX(0.05, MIN(0.7, rect.origin.y)),
                                MAX(0.20, MIN(0.96, rect.size.width)),
                                MAX(0.20, MIN(0.90, rect.size.height)));
    [[NSUserDefaults standardUserDefaults] setObject:NSStringFromCGRect(clamped) forKey:[self pk:@"tableRect"]];
    [[NSNotificationCenter defaultCenter] postNotificationName:kConfigDidChangeNotification8BP object:@"tableRect"];
}

- (void)resetTableCalibration {
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:[self pk:@"tableRect"]];
    [[NSNotificationCenter defaultCenter] postNotificationName:kConfigDidChangeNotification8BP object:@"tableRect"];
}

- (void)resetAllDefaults {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    for (NSString *k in [ud dictionaryRepresentation].allKeys) {
        if ([k hasPrefix:kPref8BP]) [ud removeObjectForKey:k];
    }
    [[NSNotificationCenter defaultCenter] postNotificationName:kConfigDidChangeNotification8BP object:nil];
}

@end
