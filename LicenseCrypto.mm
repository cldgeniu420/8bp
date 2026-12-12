#import "LicenseCrypto.h"
#import "DerUtils.h"
#import <UIKit/UIKit.h>
#import <Security/Security.h>
#import <CommonCrypto/CommonDigest.h>
#include <string>
#include <vector>

NSNotificationName const kLicenseDidChangeNotification8BP = @"com.8bp420.license.changed";
static NSString * const kSavedKeyDefaults8BP = @"com.8bp420.license.key";
static NSString * const kTrustedUtcOffsetDefaults8BP = @"com.8bp420.license.last_utc";

// Uncompressed ANSI X9.63 ECDSA P-256 Public Key (65 bytes: 0x04 || X || Y).
// Paired with telegram_serverless_bot/tgcloud/lib/crypto_keys.js.
static const uint8_t kPublicKeyX963_8BP[65] = {
    0x04, 0xA5, 0x88, 0x4F, 0xD7, 0xC8, 0xC5, 0x10, 0x3B, 0xDA, 0x6F, 0x3A, 0x52, 0x1E, 0x63, 0xCE, 0xE7, 0x62, 0xC8, 0xAB, 0x5D, 0xA6, 0x39, 0x12, 0x84, 0xE1, 0x9F, 0x65, 0x82, 0x69, 0xC3, 0x82, 0xA1, 0xD2, 0x83, 0x23, 0x34, 0x59, 0xC5, 0x96, 0x9E, 0xEA, 0xBD, 0xF2, 0xA6, 0xBE, 0xBB, 0x9A, 0x4F, 0x7F, 0xC5, 0x19, 0xDE, 0xF2, 0x47, 0x3A, 0xEE, 0x65, 0x73, 0x7D, 0x84, 0x16, 0xE7, 0x37, 0x0C
};

static NSString *FormatRemaining8BP(int64_t seconds) {
    if (seconds <= 0) return @"expired";
    if (seconds < 60) return @"<1m left";
    int64_t days = seconds / 86400;
    int64_t hours = (seconds % 86400) / 3600;
    int64_t mins = (seconds % 3600) / 60;
    if (days > 0) return [NSString stringWithFormat:@"%lldd %lldh left", days, hours];
    if (hours > 0) return [NSString stringWithFormat:@"%lldh %lldm left", hours, mins];
    return [NSString stringWithFormat:@"%lldm left", mins];
}

@implementation LicenseStatus8BP
@end

@interface LicenseManager8BP ()
@property (nonatomic, strong) LicenseStatus8BP *cachedStatus;
@property (nonatomic, assign) BOOL signatureVerified;
@property (nonatomic, assign) int64_t lastTrustedUtc;
@property (nonatomic, assign) BOOL hasTrustedUtc;
@end

@implementation LicenseManager8BP

+ (instancetype)shared {
    static LicenseManager8BP *inst = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        inst = [[LicenseManager8BP alloc] init];
    });
    return inst;
}

- (instancetype)init {
    if ((self = [super init])) {
        _lastTrustedUtc = (int64_t)[[NSUserDefaults standardUserDefaults] doubleForKey:kTrustedUtcOffsetDefaults8BP];
        NSString *saved = [[NSUserDefaults standardUserDefaults] stringForKey:kSavedKeyDefaults8BP];
        if (saved.length > 0) {
            _cachedStatus = [self verifyKeyInternal:saved];
        } else {
            _cachedStatus = [self lockedStatusWithMessage:@"No license key activated"];
        }
    }
    return self;
}

- (NSString *)deviceHWID {
    NSString *vendor = UIDevice.currentDevice.identifierForVendor.UUIDString ?: @"UNKNOWN-DEVICE";
    NSString *seed = [NSString stringWithFormat:@"8BP420|%@|%@", vendor, [NSBundle mainBundle].bundleIdentifier ?: @"8bp"];
    NSData *data = [seed dataUsingEncoding:NSUTF8StringEncoding];
    uint8_t digest[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(data.bytes, (CC_LONG)data.length, digest);
    return [NSString stringWithFormat:@"%02X%02X-%02X%02X-%02X%02X",
            digest[0], digest[1], digest[2], digest[3], digest[4], digest[5]];
}

- (LicenseStatus8BP *)lockedStatusWithMessage:(NSString *)msg {
    LicenseStatus8BP *st = [LicenseStatus8BP new];
    st.valid = NO;
    st.lifetime = NO;
    st.tier = @"locked";
    st.hwid = [self deviceHWID];
    st.expiresAtUnix = 0;
    st.message = msg;
    st.networkTimeVerified = self.hasTrustedUtc;
    return st;
}

- (int64_t)effectiveCurrentUnixTime {
    int64_t localNow = (int64_t)[[NSDate date] timeIntervalSince1970];
    return MAX(localNow, self.lastTrustedUtc);
}

- (LicenseStatus8BP *)verifyKeyInternal:(NSString *)rawKey {
    self.signatureVerified = NO;
    NSString *trimmed = [rawKey stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (![trimmed hasPrefix:@"8BP420-"]) {
        return [self lockedStatusWithMessage:@"Invalid key prefix (expected 8BP420-...)"];
    }
    NSString *body = [trimmed substringFromIndex:7];
    NSArray<NSString *> *parts = [body componentsSeparatedByString:@"."];
    if (parts.count != 2) {
        return [self lockedStatusWithMessage:@"Malformed key format"];
    }

    std::string payloadB64([parts[0] UTF8String]);
    std::string sigB64([parts[1] UTF8String]);

    std::vector<uint8_t> payloadBytes;
    std::vector<uint8_t> rawSigBytes;
    if (!crypto420::Base64UrlDecode(payloadB64, payloadBytes)) {
        return [self lockedStatusWithMessage:@"Invalid payload encoding"];
    }
    if (!crypto420::Base64UrlDecode(sigB64, rawSigBytes)) {
        return [self lockedStatusWithMessage:@"Invalid signature encoding"];
    }

    std::vector<uint8_t> derSig;
    if (rawSigBytes.size() == 64) {
        if (!crypto420::RawP256SigToDER(rawSigBytes.data(), rawSigBytes.size(), derSig)) {
            return [self lockedStatusWithMessage:@"Signature DER conversion failed"];
        }
    } else if (rawSigBytes.size() >= 68 && rawSigBytes[0] == 0x30) {
        derSig = rawSigBytes;
    } else {
        return [self lockedStatusWithMessage:@"Invalid ECDSA signature length"];
    }

    NSData *pubData = [NSData dataWithBytes:kPublicKeyX963_8BP length:sizeof(kPublicKeyX963_8BP)];
    NSDictionary *attrs = @{
        (__bridge id)kSecAttrKeyType: (__bridge id)kSecAttrKeyTypeECSECPrimeRandom,
        (__bridge id)kSecAttrKeyClass: (__bridge id)kSecAttrKeyClassPublic,
        (__bridge id)kSecAttrKeySizeInBits: @256
    };
    CFErrorRef keyErr = NULL;
    SecKeyRef pubKey = SecKeyCreateWithData((__bridge CFDataRef)pubData, (__bridge CFDictionaryRef)attrs, &keyErr);
    if (!pubKey) {
        if (keyErr) CFRelease(keyErr);
        return [self lockedStatusWithMessage:@"Public key initialization error"];
    }

    NSData *signedMsg = [parts[0] dataUsingEncoding:NSUTF8StringEncoding];
    NSData *sigData = [NSData dataWithBytes:derSig.data() length:derSig.size()];
    CFErrorRef verifyErr = NULL;
    Boolean sigOk = SecKeyVerifySignature(pubKey,
                                          kSecKeyAlgorithmECDSASignatureMessageX962SHA256,
                                          (__bridge CFDataRef)signedMsg,
                                          (__bridge CFDataRef)sigData,
                                          &verifyErr);
    CFRelease(pubKey);
    if (verifyErr) CFRelease(verifyErr);

    if (!sigOk) {
        return [self lockedStatusWithMessage:@"Cryptographic signature invalid"];
    }

    NSData *jsonBytes = [NSData dataWithBytes:payloadBytes.data() length:payloadBytes.size()];
    id obj = [NSJSONSerialization JSONObjectWithData:jsonBytes options:0 error:nil];
    if (![obj isKindOfClass:[NSDictionary class]]) {
        return [self lockedStatusWithMessage:@"Corrupted license payload JSON"];
    }
    NSDictionary *dict = (NSDictionary *)obj;

    NSString *keyHwid = [dict[@"hwid"] isKindOfClass:[NSString class]] ? dict[@"hwid"] : @"";
    NSString *myHwid = [self deviceHWID];
    if (![keyHwid isEqualToString:@"*"] && ![keyHwid.uppercaseString isEqualToString:myHwid.uppercaseString]) {
        return [self lockedStatusWithMessage:[NSString stringWithFormat:@"HWID mismatch (key bound to %@)", keyHwid]];
    }

    NSString *tier = [dict[@"tier"] isKindOfClass:[NSString class]] ? dict[@"tier"] : @"pro";
    BOOL isLifetime = ([dict[@"lifetime"] isKindOfClass:[NSNumber class]] && [dict[@"lifetime"] boolValue]) ||
                      [tier.lowercaseString isEqualToString:@"lifetime"];
    int64_t exp = [dict[@"exp"] longLongValue];
    int64_t now = [self effectiveCurrentUnixTime];

    if (!isLifetime && exp <= now) {
        return [self lockedStatusWithMessage:@"Subscription expired"];
    }

    self.signatureVerified = YES;
    LicenseStatus8BP *st = [LicenseStatus8BP new];
    st.valid = YES;
    st.lifetime = isLifetime;
    st.tier = tier;
    st.hwid = myHwid;
    st.expiresAtUnix = exp;
    st.networkTimeVerified = self.hasTrustedUtc;
    if (isLifetime) {
        st.message = @"Active (LIFETIME) • ♾ Навсегда";
    } else {
        st.message = [NSString stringWithFormat:@"Active (%@) • %@", tier.uppercaseString, FormatRemaining8BP(exp - now)];
    }
    return st;
}

- (void)reevaluateCachedExpiration {
    if (!self.signatureVerified || !self.cachedStatus.valid) return;
    if (self.cachedStatus.lifetime) {
        self.cachedStatus.networkTimeVerified = self.hasTrustedUtc;
        return;
    }
    int64_t now = [self effectiveCurrentUnixTime];
    if (self.cachedStatus.expiresAtUnix <= now) {
        self.cachedStatus = [self lockedStatusWithMessage:@"Subscription expired"];
        self.signatureVerified = NO;
        dispatch_async(dispatch_get_main_queue(), ^{
            [[NSNotificationCenter defaultCenter] postNotificationName:kLicenseDidChangeNotification8BP object:self.cachedStatus];
        });
    } else {
        self.cachedStatus.networkTimeVerified = self.hasTrustedUtc;
        self.cachedStatus.message = [NSString stringWithFormat:@"Active (%@) • %@",
                                     self.cachedStatus.tier.uppercaseString,
                                     FormatRemaining8BP(self.cachedStatus.expiresAtUnix - now)];
    }
}

- (LicenseStatus8BP *)currentStatus {
    [self reevaluateCachedExpiration];
    return self.cachedStatus;
}

- (BOOL)isUnlocked {
    [self reevaluateCachedExpiration];
    return self.cachedStatus.valid;
}

- (LicenseStatus8BP *)activateKey:(NSString *)rawKey {
    LicenseStatus8BP *st = [self verifyKeyInternal:rawKey];
    self.cachedStatus = st;
    if (st.valid) {
        [[NSUserDefaults standardUserDefaults] setObject:[rawKey stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]
                                                  forKey:kSavedKeyDefaults8BP];
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        [[NSNotificationCenter defaultCenter] postNotificationName:kLicenseDidChangeNotification8BP object:st];
    });
    return st;
}

- (void)clearSavedKey {
    self.signatureVerified = NO;
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:kSavedKeyDefaults8BP];
    self.cachedStatus = [self lockedStatusWithMessage:@"License removed"];
    [[NSNotificationCenter defaultCenter] postNotificationName:kLicenseDidChangeNotification8BP object:self.cachedStatus];
}

- (void)refreshTrustedNetworkTimeWithCompletion:(void (^)(BOOL, int64_t))completion {
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:@"https://www.apple.com/library/test/success.html"]];
    req.HTTPMethod = @"HEAD";
    req.timeoutInterval = 5.0;

    [[[NSURLSession sharedSession] dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        NSHTTPURLResponse *http = [resp isKindOfClass:[NSHTTPURLResponse class]] ? (NSHTTPURLResponse *)resp : nil;
        NSString *dateHeader = http.allHeaderFields[@"Date"];
        if (!dateHeader) {
            if (completion) dispatch_async(dispatch_get_main_queue(), ^{ completion(NO, 0); });
            return;
        }
        NSDateFormatter *df = [[NSDateFormatter alloc] init];
        df.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
        df.dateFormat = @"EEE, dd MMM yyyy HH:mm:ss zzz";
        NSDate *dt = [df dateFromString:dateHeader];
        if (!dt) {
            if (completion) dispatch_async(dispatch_get_main_queue(), ^{ completion(NO, 0); });
            return;
        }
        int64_t utc = (int64_t)[dt timeIntervalSince1970];
        if (utc > self.lastTrustedUtc) {
            self.lastTrustedUtc = utc;
            [[NSUserDefaults standardUserDefaults] setDouble:(double)utc forKey:kTrustedUtcOffsetDefaults8BP];
        }
        self.hasTrustedUtc = YES;
        [self reevaluateCachedExpiration];
        if (completion) dispatch_async(dispatch_get_main_queue(), ^{ completion(YES, utc); });
    }] resume];
}

@end
