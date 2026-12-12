#pragma once
#import <Foundation/Foundation.h>
#include "PoolPhysics.h"
#include <cstdint>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, OffsetProvenance8BP) {
    OffsetProvenanceUnknown = 0,
    OffsetProvenanceDerived,
    OffsetProvenanceObserved
};

typedef NS_ENUM(NSInteger, AddressKind8BP) {
    AddressKindRVA = 0,
    AddressKindRuntimeVA
};

struct TargetOffsets8BP {
    bool isResolved = false;
    OffsetProvenance8BP provenance = OffsetProvenanceUnknown;
    AddressKind8BP addressKind = AddressKindRVA;

    // Build-dependent RVAs inside main 8 Ball Pool Mach-O binary.
    // Explicitly unset (0 + isResolved=false) until verified on the target IPA build.
    uint64_t gameManagerPtrRVA = 0;
    uint64_t tableControllerOffset = 0;
    uint64_t ballsVectorOffset = 0;
    uint64_t cueAngleOffset = 0;
    uint64_t isMyTurnOffset = 0;
    uint64_t shotDispatchFnRVA = 0;
};

@interface TargetResolver8BP : NSObject

+ (instancetype)shared;

@property (nonatomic, readonly) uintptr_t imageSlide;
@property (nonatomic, readonly, copy) NSString *appVersion;
@property (nonatomic, readonly, copy) NSString *machoUUID;
@property (nonatomic, readonly) BOOL memoryOffsetsResolved;

- (TargetOffsets8BP)offsets;
- (BOOL)safeReadMemoryAtVA:(uintptr_t)va outBuffer:(void *)buf size:(size_t)size;
- (NSString *)buildBinaryDiagnosticReport;

@end

NS_ASSUME_NONNULL_END
