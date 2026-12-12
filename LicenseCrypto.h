#pragma once
#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

extern NSNotificationName const kLicenseDidChangeNotification8BP;

@interface LicenseStatus8BP : NSObject
@property (nonatomic, assign) BOOL valid;
@property (nonatomic, assign) BOOL lifetime;
@property (nonatomic, copy) NSString *tier;
@property (nonatomic, copy) NSString *hwid;
@property (nonatomic, assign) int64_t expiresAtUnix;
@property (nonatomic, copy) NSString *message;
@property (nonatomic, assign) BOOL networkTimeVerified;
@end

@interface LicenseManager8BP : NSObject

+ (instancetype)shared;

- (NSString *)deviceHWID;
- (LicenseStatus8BP *)currentStatus;
- (BOOL)isUnlocked;

// Validates format 8BP420-<b64url(json_payload)>.<b64url(raw64_ecdsa_sig)>
// against embedded ECDSA P-256 public key + HWID + expiration/lifetime flag.
- (LicenseStatus8BP *)activateKey:(NSString *)rawKey;
- (void)clearSavedKey;
- (void)refreshTrustedNetworkTimeWithCompletion:(void (^ _Nullable)(BOOL ok, int64_t utcUnix))completion;

@end

NS_ASSUME_NONNULL_END
