#import "TargetResolver8BP.h"
#import <UIKit/UIKit.h>
#import <mach/mach.h>
#import <mach-o/dyld.h>
#import <mach-o/loader.h>
#import <objc/runtime.h>

static NSString *ReadMainMachOUUID8BP(void) {
    const struct mach_header_64 *hdr = (const struct mach_header_64 *)_dyld_get_image_header(0);
    if (!hdr || hdr->magic != MH_MAGIC_64) return @"Unknown";
    const uint8_t *ptr = (const uint8_t *)(hdr + 1);
    for (uint32_t i = 0; i < hdr->ncmds; ++i) {
        const struct load_command *lc = (const struct load_command *)ptr;
        if (lc->cmd == LC_UUID && lc->cmdsize >= sizeof(struct uuid_command)) {
            const struct uuid_command *uc = (const struct uuid_command *)lc;
            NSUUID *u = [[NSUUID alloc] initWithUUIDBytes:uc->uuid];
            return u.UUIDString ?: @"Unknown";
        }
        ptr += lc->cmdsize;
    }
    return @"Unknown";
}

static NSArray<NSString *> *ScanClasses8BP(NSString *substr, NSUInteger limit) {
    NSMutableArray<NSString *> *res = [NSMutableArray array];
    int count = objc_getClassList(NULL, 0);
    if (count <= 0) return res;
    Class *list = (Class *)calloc((size_t)count, sizeof(Class));
    if (!list) return res;
    count = objc_getClassList(list, count);
    for (int i = 0; i < count && res.count < limit; ++i) {
        const char *name = class_getName(list[i]);
        if (!name) continue;
        NSString *ns = [NSString stringWithUTF8String:name];
        if (ns && [ns rangeOfString:substr options:NSCaseInsensitiveSearch].location != NSNotFound) {
            [res addObject:ns];
        }
    }
    free(list);
    return res;
}

@interface TargetResolver8BP ()
@property (nonatomic, assign) uintptr_t imageSlide;
@property (nonatomic, copy) NSString *appVersion;
@property (nonatomic, copy) NSString *machoUUID;
@property (nonatomic, assign) TargetOffsets8BP currentOffsets;
@end

@implementation TargetResolver8BP

+ (instancetype)shared {
    static TargetResolver8BP *inst = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        inst = [[TargetResolver8BP alloc] init];
    });
    return inst;
}

- (instancetype)init {
    if ((self = [super init])) {
        _imageSlide = (uintptr_t)_dyld_get_image_vmaddr_slide(0);
        NSDictionary *info = [NSBundle mainBundle].infoDictionary;
        _appVersion = [NSString stringWithFormat:@"%@ (%@)",
                       info[@"CFBundleShortVersionString"] ?: @"?",
                       info[@"CFBundleVersion"] ?: @"?"];
        _machoUUID = ReadMainMachOUUID8BP();

        // Explicitly UNRESOLVED by default: no invented offsets for latest 8 Ball Pool build.
        TargetOffsets8BP off{};
        off.isResolved = false;
        off.provenance = OffsetProvenanceUnknown;
        off.addressKind = AddressKindRVA;
        _currentOffsets = off;
    }
    return self;
}

- (BOOL)memoryOffsetsResolved {
    return self.currentOffsets.isResolved && self.currentOffsets.gameManagerPtrRVA != 0;
}

- (TargetOffsets8BP)offsets {
    return self.currentOffsets;
}

- (BOOL)safeReadMemoryAtVA:(uintptr_t)va outBuffer:(void *)buf size:(size_t)size {
    if (va < 0x100000000ULL || !buf || size == 0 || size > 65536) return NO;
    vm_size_t outSize = 0;
    kern_return_t kr = vm_read_overwrite(mach_task_self(),
                                         (vm_address_t)va,
                                         (vm_size_t)size,
                                         (vm_address_t)buf,
                                         &outSize);
    return (kr == KERN_SUCCESS && outSize == size);
}

- (NSString *)buildBinaryDiagnosticReport {
    NSMutableString *s = [NSMutableString string];
    [s appendString:@"=== 8BP 420 Binary & Target Diagnostics ===\n"];
    [s appendFormat:@"Bundle: %@\n", [NSBundle mainBundle].bundleIdentifier ?: @"?"];
    [s appendFormat:@"Version: %@\n", self.appVersion];
    [s appendFormat:@"Mach-O UUID: %@\n", self.machoUUID];
    [s appendFormat:@"ASLR Slide: 0x%lx\n", (unsigned long)self.imageSlide];
    [s appendFormat:@"Memory Offsets: %@\n\n", self.memoryOffsetsResolved ? @"RESOLVED" : @"UNRESOLVED (Manual/Visual ESP active; live memory Auto-Play requires IPA RVAs)"];

    for (NSString *q in @[@"Pool", @"Ball", @"Cue", @"Table", @"GameManager", @"Miniclip", @"Cocos"]) {
        NSArray *found = ScanClasses8BP(q, 8);
        [s appendFormat:@"Classes[%@] (%lu): %@\n", q, (unsigned long)found.count, [found componentsJoinedByString:@", "]];
    }
    return s;
}

@end
