#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import "ESPOverlay8BP.h"
#import "LicenseCrypto.h"

@interface MenuGestureHost8BP : NSObject <UIGestureRecognizerDelegate>
+ (instancetype)shared;
- (void)attachToKeyWindow;
@end

@implementation MenuGestureHost8BP

+ (instancetype)shared {
    static MenuGestureHost8BP *inst = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        inst = [[MenuGestureHost8BP alloc] init];
    });
    return inst;
}

- (void)attachToKeyWindow {
    UIWindow *win = ActiveKeyWindow8BP();
    if (!win) return;

    for (UIGestureRecognizer *gr in win.gestureRecognizers) {
        if ([gr.name isEqualToString:@"8BP420_ThreeFingerDoubleTap"]) return;
    }

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleTrigger)];
    tap.name = @"8BP420_ThreeFingerDoubleTap";
    tap.numberOfTouchesRequired = 3;
    tap.numberOfTapsRequired = 2;
    tap.cancelsTouchesInView = NO;
    tap.delaysTouchesBegan = NO;
    tap.delaysTouchesEnded = NO;
    tap.delegate = self;
    [win addGestureRecognizer:tap];
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer
shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)otherGestureRecognizer {
    return YES;
}

- (void)handleTrigger {
    [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium] impactOccurred];
    [ESPOverlayHost8BP.shared presentMenu];
}

@end

__attribute__((constructor))
static void InitTweak8BP(void) {
    @autoreleasepool {
        [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidBecomeActiveNotification
                                                          object:nil
                                                           queue:[NSOperationQueue mainQueue]
                                                      usingBlock:^(NSNotification * _Nonnull note) {
            [LicenseManager8BP.shared refreshTrustedNetworkTimeWithCompletion:nil];
            [ESPOverlayHost8BP.shared attachToKeyWindow];
            [MenuGestureHost8BP.shared attachToKeyWindow];
        }];
    }
}
