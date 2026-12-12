/* Exercise the same scan, job conversion and preview path as the macOS GUI. GPL v2. */
@import Cocoa;
@import HandBrakeKit;

int main(int argc, const char **argv)
{
    @autoreleasepool
    {
        NSCAssert(argc == 4 || argc == 5, @"Pass source, preset JSON and destination PNG");
        [HBCore initGlobal];
        NSURL *url = [NSURL fileURLWithPath:@(argv[1])];
        NSData *data = [NSData dataWithContentsOfFile:@(argv[2])];
        NSDictionary *source = [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL][@"PresetList"][0];
        HBPreset *preset = [[HBPreset alloc] initWithDictionary:source];
        HBCore *core = [[HBCore alloc] initWithLogLevel:1 queue:dispatch_get_main_queue()];
        __block BOOL done = NO;
        [core scanURLs:@[url] titleIndex:1 previews:10 minDuration:0 maxDuration:0 keepPreviews:YES
           hardwareDecoder:NO keepDuplicateTitles:NO progressHandler:^(HBState state, HBProgress progress, NSString *info) {}
           completionHandler:^(HBCoreResult result) {
            NSCAssert(core.titles.count, @"Scan");
            HBJob *job = [[HBJob alloc] initWithTitle:core.titles.firstObject preset:preset];
            job.destinationFolderURL = url.URLByDeletingLastPathComponent;
            job.destinationFileName = @"preview-test.mp4";
            if (argc == 5)
            {
                job.picture.anamorphicMode = HBPictureAnarmophicModeCustom;
                job.picture.keepAspectRatio = NO;
                job.picture.parNum = 27;
                job.picture.parDen = 20;
                job.picture.width = 1920;
                job.picture.height = 1080;
                CGImageRef wide = [core copyImageAtIndex:5 job:job];
                NSCAssert(wide && CGImageGetWidth(wide) == 2592, @"Anamorphic preview");
                NSBitmapImageRep *bitmap = [[NSBitmapImageRep alloc] initWithCGImage:wide];
                NSData *data = [bitmap representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
                NSCAssert([data writeToFile:@(argv[3]) atomically:YES], @"Write wide preview");
                CGImageRelease(wide);
                done = YES;
                return;
            }
            NSCAssert(job.filters.activeWatermarks.count == 2, @"Job layers");
            CGImageRef image = [core copyImageAtIndex:5 job:job];
            NSCAssert(image && CGImageGetWidth(image) == 1280, @"Preview");
            NSBitmapImageRep *rep = [[NSBitmapImageRep alloc] initWithCGImage:image];
            NSData *png = [rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
            NSCAssert([png writeToFile:@(argv[3]) atomically:YES], @"Write preview");
            CGImageRelease(image);
            NSData *archive = [NSKeyedArchiver archivedDataWithRootObject:job requiringSecureCoding:YES error:NULL];
            HBJob *restored = [NSKeyedUnarchiver unarchivedObjectOfClass:HBJob.class fromData:archive error:NULL];
            NSCAssert([restored.filters.watermarks isEqual:job.filters.watermarks], @"Full job archive");
            restored.title = core.titles.firstObject;
            HBJob *second = [restored copy];
            // HBJob copies intentionally omit the weak title. Rebind as the queue worker does.
            second.title = core.titles.firstObject;
            second.filters.watermarksDisabled = YES;
            second.destinationFileName = @"second.mp4";
            HBCoreProgressHandler progress = ^(HBState state, HBProgress progress, NSString *info) {};
            [core encodeJob:restored progressHandler:progress completionHandler:^(HBCoreResult first) {
                NSCAssert(first.code == HBCoreResultCodeDone, @"Restored job encode");
                [core encodeJob:second progressHandler:progress completionHandler:^(HBCoreResult next) {
                    NSCAssert(next.code == HBCoreResultCodeDone, @"Second job encode");
                    done = YES;
                }];
            }];
        }];
        NSDate *end = [NSDate dateWithTimeIntervalSinceNow:30];
        while (!done && end.timeIntervalSinceNow > 0)
            [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.1]];
        NSCAssert(done, @"Preview timeout");
        core = nil;
        [HBCore closeGlobal];
    }
    return 0;
}
