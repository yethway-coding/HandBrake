/* Kiwi Encoder. Distributed under the GNU GPL v2. */
#import <Foundation/Foundation.h>

@class HBJob;

typedef NS_ENUM(NSInteger, HBSourceMode) {
    HBSourceMatch,
    HBSourceBalanced,
    HBSourceHardware
};

NS_ASSUME_NONNULL_BEGIN
@interface HBSourcePreset : NSObject
@property (nonatomic, readonly, nullable) NSString *encoderInfo;
@property (nonatomic, readonly) NSInteger depth;
@property (nonatomic, readonly) NSInteger bitrate;
@property (nonatomic, readonly) NSString *codec;
@property (nonatomic, readonly, nullable) NSString *sourceFormat;
@property (nonatomic) BOOL useSourceFormat;
+ (nullable instancetype)inspectURL:(NSURL *)url;
- (NSString *)summaryForMode:(HBSourceMode)mode;
- (nullable NSString *)validationErrorForJob:(HBJob *)job mode:(HBSourceMode)mode;
- (void)applyToJob:(HBJob *)job mode:(HBSourceMode)mode;
@end
NS_ASSUME_NONNULL_END
