/* Kiwi Encoder. Distributed under the GNU GPL v2. */
#import "HBSourcePreset.h"
#import "HBTitle+Private.h"
#import "HBJob.h"
#import "HBVideo.h"
#import "HBPicture.h"
#include <libavformat/avformat.h>
#include <libavcodec/avcodec.h>
#include <libavutil/pixdesc.h>
#include <libavutil/avstring.h>

@interface HBSourcePreset ()
@property (nonatomic) int sourceContainer;
@property (nonatomic, copy) NSDictionary<NSString *, NSString *> *options;
@end

@implementation HBSourcePreset

// Only accept unregistered user data from the selected video decoder.
// Never pass a source's raw options to an encoder.
static NSString *EncoderText(AVFormatContext *fmt, int index)
{
    AVCodecParameters *par = fmt->streams[index]->codecpar;
    if (par->codec_id != AV_CODEC_ID_HEVC && par->codec_id != AV_CODEC_ID_H264)
        return nil;
    const AVCodec *codec = avcodec_find_decoder(par->codec_id);
    if (!codec) return nil;
    AVCodecContext *ctx = avcodec_alloc_context3(codec);
    AVPacket *pkt = av_packet_alloc();
    AVFrame *frame = av_frame_alloc();
    NSString *result = nil;
    if (ctx && pkt && frame && avcodec_parameters_to_context(ctx, par) >= 0)
    {
        ctx->thread_count = 1;
        ctx->max_pixels = 8192 * 4320;
        if (avcodec_open2(ctx, codec, NULL) >= 0)
        {
            for (int i = 0, count = 0; i < 256 && count < 24 && !result; i++)
            {
                if (av_read_frame(fmt, pkt) < 0) break;
                if (pkt->stream_index == index && avcodec_send_packet(ctx, pkt) >= 0)
                {
                    count++;
                    while (avcodec_receive_frame(ctx, frame) >= 0)
                    {
                        for (int j = 0; j < frame->nb_side_data; j++)
                        {
                            AVFrameSideData *sd = frame->side_data[j];
                            if (sd->type != AV_FRAME_DATA_SEI_UNREGISTERED || sd->size <= 16 || sd->size > 16384) continue;
                            NSString *s = [[NSString alloc] initWithBytes:sd->data + 16 length:sd->size - 16 encoding:NSASCIIStringEncoding];
                            if ([s hasPrefix:par->codec_id == AV_CODEC_ID_HEVC ? @"x265 " : @"x264 "])
                            {
                                result = [s stringByTrimmingCharactersInSet:NSCharacterSet.controlCharacterSet];
                                break;
                            }
                        }
                        av_frame_unref(frame);
                    }
                }
                av_packet_unref(pkt);
            }
        }
    }
    av_frame_free(&frame);
    av_packet_free(&pkt);
    avcodec_free_context(&ctx);
    return result;
}

+ (instancetype)inspectURL:(NSURL *)url
{
    NSNumber *regular = nil;
    if (!url.isFileURL || ![url getResourceValue:&regular forKey:NSURLIsRegularFileKey error:nil] || !regular.boolValue) return nil;
    AVFormatContext *fmt = NULL;
    AVDictionary *opts = NULL;
    av_dict_set(&opts, "protocol_whitelist", "file", 0);
    av_dict_set(&opts, "format_whitelist", "matroska,webm,mov,mp4,m4a,3gp,3g2,mj2,mpegts,avi,h264,hevc", 0);
    av_dict_set(&opts, "probesize", "5000000", 0);
    av_dict_set(&opts, "analyzeduration", "3000000", 0);
    int status = avformat_open_input(&fmt, url.fileSystemRepresentation, NULL, &opts);
    av_dict_free(&opts);
    if (status < 0) return nil;
    HBSourcePreset *source = nil;
    if (avformat_find_stream_info(fmt, NULL) >= 0)
    {
        int index = av_find_best_stream(fmt, AVMEDIA_TYPE_VIDEO, -1, -1, NULL, 0);
        if (index >= 0)
        {
            AVCodecParameters *par = fmt->streams[index]->codecpar;
            const AVPixFmtDescriptor *desc = av_pix_fmt_desc_get(par->format);
            source = [[self alloc] init];
            source->_codec = @(avcodec_get_name(par->codec_id));
            source->_depth = desc ? desc->comp[0].depth : 0;
            source->_bitrate = par->bit_rate / 1000;

            // FFmpeg shares demuxers between MKV/WebM and MP4/QuickTime.
            // Only offer formats we can identify and write with these encoders.
            NSString *ext = url.pathExtension.lowercaseString;
            if ([ext isEqual:@"mkv"] && av_match_name("matroska", fmt->iformat->name))
                source.sourceContainer = HB_MUX_MKV;
            else if (([ext isEqual:@"mp4"] || [ext isEqual:@"m4v"]) && av_match_name("mp4", fmt->iformat->name))
                source.sourceContainer = HB_MUX_MP4;
            source.useSourceFormat = source.sourceContainer != 0;
            source->_encoderInfo = EncoderText(fmt, index);
            NSMutableDictionary *values = [NSMutableDictionary dictionary];
            for (NSString *token in [[source.encoderInfo componentsSeparatedByString:@"options: "].lastObject componentsSeparatedByString:@" "])
            {
                NSArray *pair = [token componentsSeparatedByString:@"="];
                if (pair.count == 2) values[pair[0]] = pair[1];
                else if ([token hasPrefix:@"no-"]) values[[token substringFromIndex:3]] = @"0";
                else if (token.length) values[token] = @"1";
            }
            source.options = values;
        }
    }
    avformat_close_input(&fmt);
    return source;
}

- (NSNumber *)number:(NSString *)key min:(double)min max:(double)max
{
    NSString *s = self.options[key];
    if (!s.length || s.length > 10 || [s rangeOfString:@"^[0-9]+([.][0-9]+)?$" options:NSRegularExpressionSearch].location == NSNotFound) return nil;
    double v = s.doubleValue;
    return v >= min && v <= max ? @(v) : nil;
}

- (BOOL)isUltra
{
    NSDictionary *o = self.options;
    return [self.encoderInfo hasPrefix:@"x265 "] && [o[@"ctu"] isEqual:@"32"] &&
        [o[@"ref"] isEqual:@"1"] && [o[@"subme"] isEqual:@"0"] &&
        [o[@"rc-lookahead"] isEqual:@"5"] && [o[@"b-adapt"] isEqual:@"0"] &&
        [o[@"rd"] isEqual:@"2"] && [o[@"min-cu-size"] isEqual:@"16"];
}

- (NSString *)extras
{
    NSMutableArray *args = [NSMutableArray array];
    NSDictionary *limits = @{@"keyint":@1000, @"min-keyint":@250, @"bframes":@8, @"ref":@6,
                             @"aq-mode":@4, @"aq-strength":@3, @"psy-rd":@5, @"psy-rdoq":@10,
                             @"rc-lookahead":@120, @"lookahead-slices":@16, @"frame-threads":@8};
    for (NSString *key in [limits.allKeys sortedArrayUsingSelector:@selector(compare:)])
    {
        BOOL fractional = [key hasPrefix:@"psy-"] || [key isEqual:@"aq-strength"];
        NSNumber *n = [self number:key min:([key isEqual:@"ref"] || [key isEqual:@"keyint"] || [key isEqual:@"frame-threads"]) ? 1 : 0 max:[limits[key] doubleValue]];
        if (!n || (!fractional && n.intValue != n.doubleValue)) continue;
        if ([key isEqual:@"min-keyint"] && n.intValue > [self number:@"keyint" min:1 max:1000].intValue) continue;
        if ([key isEqual:@"rc-lookahead"] && n.intValue <= MAX(4, [self.options[@"bframes"] intValue])) continue;
        [args addObject:[NSString stringWithFormat:@"%@=%@", key, n]];
    }
    for (NSString *key in @[@"cutree", @"deblock", @"sao", @"weightp", @"weightb", @"b-pyramid"])
    {
        NSString *v = self.options[key];
        if ([v isEqual:@"0"] || [v isEqual:@"1"])
            [args addObject:[key stringByAppendingString:[v isEqual:@"0"] ? @"=false" : @"=true"]];
    }
    return [args componentsJoinedByString:@":"];
}

- (int)encoderForMode:(HBSourceMode)mode
{
    if (mode == HBSourceHardware) return HB_VCODEC_VT_H265_10BIT;
    if (mode == HBSourceBalanced) return HB_VCODEC_X265_10BIT;
    BOOL ten = self.depth == 10;
    if ([self.codec isEqual:@"hevc"]) return ten ? HB_VCODEC_X265_10BIT : HB_VCODEC_X265_8BIT;
    if ([self.codec isEqual:@"h264"]) return ten ? HB_VCODEC_X264_10BIT : HB_VCODEC_X264_8BIT;
    return 0;
}

- (NSNumber *)sourceRF
{
    return [self.options[@"rc"] isEqual:@"crf"] ? [self number:@"crf" min:1 max:51] : nil;
}

- (NSString *)presetForMode:(HBSourceMode)mode
{
    if (mode == HBSourceHardware) return @"quality";
    return mode == HBSourceMatch && self.isUltra ? @"ultrafast" : @"medium";
}

- (double)qualityForMode:(HBSourceMode)mode
{
    if (mode == HBSourceHardware) return 58;
    if (mode == HBSourceMatch && self.sourceRF) return self.sourceRF.doubleValue;
    return mode == HBSourceMatch && [self.codec isEqual:@"h264"] ? 20 : 23;
}

- (NSString *)summaryForMode:(HBSourceMode)mode
{
    NSString *reported = self.encoderInfo ? [self.encoderInfo componentsSeparatedByString:@" - "].firstObject : @"Unknown encoder";
    NSString *rate = self.bitrate > 0 ? [NSString stringWithFormat:@"%ld kbps", (long)self.bitrate] : @"bitrate unavailable";
    const char *name = hb_video_encoder_get_name([self encoderForMode:mode]);
    NSString *extra = mode == HBSourceMatch && [self.encoderInfo hasPrefix:@"x265 "] ? self.extras : @"";
    return [NSString stringWithFormat:@"%@ · %@ · %@\nSource CRF %@\n\n%@ · %@ · %@ %.2g\n%@\n%@",
            self.codec.uppercaseString, reported, rate, self.sourceRF ?: @"unknown", name ? @(name) : @"Unavailable",
            [self presetForMode:mode], mode == HBSourceHardware ? @"CQ" : @"RF", [self qualityForMode:mode],
            mode == HBSourceMatch && self.isUltra ? @"Estimated preset from x265 options." : @"Suggested preset. Missing values use defaults.",
            extra.length ? extra : @"No advanced options copied."];
}

- (NSString *)sourceFormat
{
    switch (self.sourceContainer)
    {
        case HB_MUX_MKV: return @"MKV";
        case HB_MUX_MP4: return @"MP4";
        default: return nil;
    }
}

- (int)containerForJob:(HBJob *)job
{
    return self.useSourceFormat && self.sourceContainer ? self.sourceContainer : job.container;
}

- (NSString *)validationErrorForJob:(HBJob *)job mode:(HBSourceMode)mode
{
    int encoder = [self encoderForMode:mode];
    if (mode == HBSourceMatch && (self.depth != 8 && self.depth != 10))
        return @"Match requires an 8- or 10-bit H.264 or HEVC source.";
    for (const hb_encoder_t *e = hb_video_encoder_get_next(NULL); e; e = hb_video_encoder_get_next(e))
    {
        if (e->codec != encoder || !(e->muxers & [self containerForJob:job])) continue;
        if (!hb_video_quality_is_supported(encoder)) return @"Constant quality is unavailable on this device.";
        if (!job.title || job.title.width < 32 || job.title.height < 32) return @"Open a valid video source.";
        return nil;
    }
    return @"Encoder unavailable for this source or container. Try MP4 or MKV and another mode.";
}

- (void)applyToJob:(HBJob *)job mode:(HBSourceMode)mode
{
    if ([self validationErrorForJob:job mode:mode]) return;
    int container = [self containerForJob:job];
    if (container != job.container) job.container = container;
    HBVideo *v = job.video;
    v.encoder = [self encoderForMode:mode];
    v.preset = [self presetForMode:mode];
    v.tune = @"none";
    v.fastDecode = NO;
    v.profile = (v.encoder == HB_VCODEC_X265_10BIT || v.encoder == HB_VCODEC_VT_H265_10BIT) ? @"main10" : @"auto";
    v.level = @"auto";
    v.videoOptionExtra = mode == HBSourceMatch && [self.encoderInfo hasPrefix:@"x265 "] ? self.extras : @"";
    v.frameRate = 0;
    v.frameRateMode = HBVideoFrameRateModeVFR_PFR;
    v.qualityType = HBVideoQualityTypeConstantQuality;
    v.quality = [self qualityForMode:mode];
    v.multiPass = NO;
    v.turboMultiPass = NO;
}
@end
