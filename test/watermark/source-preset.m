// Inputs in order: x265 Main 10 RF23 ultrafast MKV, untagged VT HEVC MP4, x264 RF22.
@import HandBrakeKit;

static HBSourcePreset *inspect(const char *path)
{
    return [HBSourcePreset inspectURL:[NSURL fileURLWithPath:@(path)]];
}

int main(int argc, char **argv)
{
    @autoreleasepool
    {
        if (argc != 4) return 2;
        [HBCore initGlobal];
        HBSourcePreset *source = inspect(argv[1]);
        NSCAssert(source.depth == 10 && [source.codec isEqual:@"hevc"], @"HEVC depth");
        NSCAssert(source.useSourceFormat && [source.sourceFormat isEqual:@"MKV"], @"Match MKV by default");
        HBSourcePreset *mp4 = inspect(argv[2]);
        NSCAssert(mp4.useSourceFormat && [mp4.sourceFormat isEqual:@"MP4"], @"Match MP4 by default");
        NSString *match = [source summaryForMode:HBSourceMatch];
        NSCAssert([match containsString:@"ultrafast"] && [match containsString:@"RF 23"], @"x265 estimate");
        NSCAssert([match containsString:@"rc-lookahead=5"], @"Constrained options");
        NSCAssert(![[source summaryForMode:HBSourceHardware] containsString:@"rc-lookahead"], @"No x265 options on VT");
        NSCAssert([[source summaryForMode:HBSourceBalanced] containsString:@"medium"], @"Balanced mode");
        NSCAssert([[mp4 summaryForMode:HBSourceMatch] containsString:@"Source CRF unknown"], @"Missing SEI");
        NSCAssert([[inspect(argv[3]) summaryForMode:HBSourceMatch] containsString:@"RF 22"], @"x264");
        NSCAssert(inspect(__FILE__) == nil, @"Invalid file");
        NSCAssert([HBSourcePreset inspectURL:[NSURL URLWithString:@"https://example.invalid/video"]] == nil, @"Local only");
    }
    return 0;
}
