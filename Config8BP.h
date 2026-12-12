#pragma once
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>

NS_ASSUME_NONNULL_BEGIN

extern NSNotificationName const kConfigDidChangeNotification8BP;

@interface Config8BP : NSObject

+ (instancetype)shared;

// ESP Features
@property (nonatomic, assign) BOOL espEnabled;
@property (nonatomic, assign) BOOL showGuideline;
@property (nonatomic, assign) NSInteger maxCushionBounces;   // 1..4
@property (nonatomic, assign) BOOL showGhostBall;
@property (nonatomic, assign) BOOL showObjectTrajectory;
@property (nonatomic, assign) BOOL showObjectRebound;
@property (nonatomic, assign) BOOL showTangentDeflection;
@property (nonatomic, assign) BOOL showScratchWarning;
@property (nonatomic, assign) BOOL showPocketRings;
@property (nonatomic, assign) BOOL showBestShotOverlay;
@property (nonatomic, assign) BOOL showPowerGauge;
@property (nonatomic, assign) BOOL showTableBounds;
@property (nonatomic, assign) float lineWidth;
@property (nonatomic, assign) float overlayOpacity;
@property (nonatomic, assign) NSInteger colorPresetIndex;    // 0=Neon Cyan, 1=Apple Pink, 2=Emerald, 3=Gold

// Auto-Play & Shot Solver
@property (nonatomic, assign) BOOL autoPlayEnabled;
@property (nonatomic, assign) BOOL allowBankShots;
@property (nonatomic, assign) NSInteger targetGroupFilter;   // -1=All, 1=Solids, 2=Stripes, 3=8-Ball
@property (nonatomic, assign) float humanizeDelaySec;        // 0.3..2.0
@property (nonatomic, assign) float powerMultiplier;         // 0.8..1.2

// Calibration & Controls
@property (nonatomic, assign) BOOL calibrationMode;
@property (nonatomic, assign) BOOL interactiveHandlesEnabled;
@property (nonatomic, assign) CGRect calibratedTableRectNormalized; // [0..1] screen coords

- (void)resetTableCalibration;
- (void)resetAllDefaults;

@end

NS_ASSUME_NONNULL_END
