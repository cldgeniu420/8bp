#pragma once
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

UIWindow * _Nullable ActiveKeyWindow8BP(void);
UIViewController * _Nullable TopViewController8BP(void);

@interface ESPOverlayHost8BP : NSObject

+ (instancetype)shared;

- (void)attachToKeyWindow;
- (void)refreshOverlay;
- (void)presentMenu;

@end

NS_ASSUME_NONNULL_END
