#import <Foundation/Foundation.h>

#if __has_attribute(swift_private)
#define AC_SWIFT_PRIVATE __attribute__((swift_private))
#else
#define AC_SWIFT_PRIVATE
#endif

/// The "JoshuaTreeBanner" asset catalog image resource.
static NSString * const ACImageNameJoshuaTreeBanner AC_SWIFT_PRIVATE = @"JoshuaTreeBanner";

/// The "KingsCanyon" asset catalog image resource.
static NSString * const ACImageNameKingsCanyon AC_SWIFT_PRIVATE = @"KingsCanyon";

/// The "LakeTahoe" asset catalog image resource.
static NSString * const ACImageNameLakeTahoe AC_SWIFT_PRIVATE = @"LakeTahoe";

/// The "Sierra" asset catalog image resource.
static NSString * const ACImageNameSierra AC_SWIFT_PRIVATE = @"Sierra";

/// The "Yosemite" asset catalog image resource.
static NSString * const ACImageNameYosemite AC_SWIFT_PRIVATE = @"Yosemite";

#undef AC_SWIFT_PRIVATE
