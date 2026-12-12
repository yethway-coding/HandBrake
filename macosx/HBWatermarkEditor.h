/* Part of HandBrake. GNU GPL v2. See COPYING. */
#import <Cocoa/Cocoa.h>
@class HBFilters;

@interface HBWatermarkEditor : NSStackView
@property (nonatomic, weak) HBFilters *filters;
@end
