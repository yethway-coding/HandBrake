/* Standalone HandBrakeKit watermark regression. GNU GPL v2. */
#import <Cocoa/Cocoa.h>
@import HandBrakeKit;
#import "HBWatermarkEditor.h"

@interface HBFilters (PresetTest)
- (void)writeToPreset:(HBMutablePreset *)preset;
- (void)applyPreset:(HBPreset *)preset jobSettings:(NSDictionary *)settings;
@end

int main(int argc, const char **argv)
{
    @autoreleasepool
    {
        NSCAssert(argc == 2, @"Pass a HandBrake JSON preset with two layers");
        NSData *data = [NSData dataWithContentsOfFile:@(argv[1])];
        NSDictionary *source = [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL][@"PresetList"][0];
        HBMutablePreset *preset = [[HBMutablePreset alloc] initWithDictionary:source];
        HBFilters *filters = [[HBFilters alloc] init];
        [filters applyPreset:preset jobSettings:@{}];
        NSCAssert(filters.activeWatermarks.count == 2, @"Preset import");
        filters.watermarksDisabled = YES;
        NSCAssert(filters.activeWatermarks.count == 0 && filters.watermarks.count == 2, @"Global bypass");
        filters.watermarksDisabled = NO;
        HBFilters *snapshot = filters.copy;
        filters.watermarks = @[];
        NSCAssert(snapshot.watermarks.count == 2, @"Batch independence");
        NSData *archive = [NSKeyedArchiver archivedDataWithRootObject:snapshot requiringSecureCoding:YES error:NULL];
        HBFilters *restored = [NSKeyedUnarchiver unarchivedObjectOfClass:HBFilters.class fromData:archive error:NULL];
        NSCAssert([snapshot.watermarks isEqual:restored.watermarks], @"Queue restore");
        [restored writeToPreset:preset];
        [filters applyPreset:preset jobSettings:@{}];
        NSCAssert([filters.watermarks isEqual:snapshot.watermarks], @"Preset round trip");
        NSLog(@"Archive, copy and preset round trip passed");
        [NSApplication sharedApplication];
        HBWatermarkEditor *editor = [[HBWatermarkEditor alloc] initWithFrame:NSZeroRect];
        editor.filters = filters;
        NSLog(@"Editor fitting size %@", NSStringFromSize(editor.fittingSize));
        NSCAssert(editor.fittingSize.width < 850 && editor.fittingSize.height > 100, @"Editor layout");
        filters.watermarks = @[];
        NSCAssert(editor.fittingSize.height < 60, @"Collapsed layout");
        filters.watermarks = snapshot.watermarks;
        NSCAssert(editor.fittingSize.height > 100, @"Reopened layout");
    }
    return 0;
}
