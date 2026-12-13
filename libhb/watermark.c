/* Image watermark renderer. Part of HandBrake, GNU GPL v2. See COPYING. */
#if defined(__APPLE__) || defined(_WIN32)
#ifdef _WIN32
#define COBJMACROS
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <wincodec.h>
#else
#include <ImageIO/ImageIO.h>
#endif
#include "handbrake/handbrake.h"

typedef struct
{
    hb_buffer_t *image;
    uint8_t *alpha;
    double start, end, fade_in, fade_out, opacity;
    int last_gain;
} layer_t;

struct hb_filter_private_s
{
    hb_blend_object_t blend;
    double offset;
    int still;
    int count;
    layer_t layers[];
};

static void watermark_close(hb_filter_object_t *filter)
{
    hb_filter_private_t *pv = filter->private_data;
    if (!pv)
        return;
    for (int i = 0; i < pv->count; i++)
    {
        hb_buffer_close(&pv->layers[i].image);
        free(pv->layers[i].alpha);
    }
    if (pv->blend.private_data)
        pv->blend.close(&pv->blend);
    free(pv);
    filter->private_data = NULL;
}

static void copy_pixels(layer_t *layer, hb_filter_init_t *init,
                        const uint8_t *rgba, int w, int h)
{
    hb_csp_convert_f convert = hb_get_rgb2yuv_function(init->color_matrix);
    hb_buffer_t *buf = layer->image;
    for (int y = 0; y < h; y++)
    {
        for (int x = 0; x < w; x++, rgba += 4)
        {
            // Interpolate premultiplied colors, then undo premultiplication
            // exactly once for the straight-alpha subtitle compositor.
            int a = rgba[3], rgb = 0;
            if (a)
                for (int c = 0; c < 3; c++)
                    rgb = (rgb << 8) | MIN(255, (rgba[c] * 255 + a / 2) / a);
            int yuv = convert(rgb);
            int luma = yuv >> 16, u = yuv & 255, v = (yuv >> 8) & 255;
            if (init->color_range == AVCOL_RANGE_JPEG)
            {
                luma = (luma - 16) * 255 / 219;
                u = (u - 16) * 255 / 224;
                v = (v - 16) * 255 / 224;
            }
            buf->plane[0].data[y * buf->plane[0].stride + x] = luma;
            buf->plane[1].data[y * buf->plane[1].stride + x] = u;
            buf->plane[2].data[y * buf->plane[2].stride + x] = v;
            layer->alpha[y * w + x] = a;
        }
    }
}

#ifdef __APPLE__
typedef CGImageRef watermark_image_t;
#define release_image CGImageRelease
#define image_width CGImageGetWidth
#define image_height CGImageGetHeight

// Decode with orientation applied. Bound the working set even for huge originals.
static CGImageRef load_image(const char *path, int limit)
{
    if (path[0] != '/')
        return NULL;
    CFURLRef url = CFURLCreateFromFileSystemRepresentation(NULL,
                          (const UInt8 *)path, strlen(path), false);
    if (!url)
        return NULL;
    CGImageSourceRef src = CGImageSourceCreateWithURL(url, NULL);
    CFRelease(url);
    if (!src)
        return NULL;
    CGImageRef image = NULL;
    CFStringRef type = CGImageSourceGetType(src);
    if (type && (CFEqual(type, CFSTR("public.png")) || CFEqual(type, CFSTR("public.jpeg"))))
    {
        CFNumberRef size = CFNumberCreate(NULL, kCFNumberIntType, &limit);
        const void *keys[] = { kCGImageSourceCreateThumbnailFromImageAlways,
                               kCGImageSourceCreateThumbnailWithTransform,
                               kCGImageSourceThumbnailMaxPixelSize };
        const void *values[] = { kCFBooleanTrue, kCFBooleanTrue, size };
        CFDictionaryRef options = CFDictionaryCreate(NULL, keys, values, 3, NULL, NULL);
        image = CGImageSourceCreateThumbnailAtIndex(src, 0, options);
        if (image && CGImageSourceGetStatusAtIndex(src, 0) != kCGImageStatusComplete)
        {
            release_image(image);
            image = NULL;
        }
        CFRelease(options);
        CFRelease(size);
    }
    CFRelease(src);
    return image;
}

static int rasterize(layer_t *layer, CGImageRef image, hb_filter_init_t *init,
                     int w, int h)
{
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef ctx = CGBitmapContextCreate(NULL, w, h, 8, w * 4, space,
                        kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(space);
    if (!ctx)
        return 1;
    CGContextSetInterpolationQuality(ctx, kCGInterpolationHigh);
    CGContextDrawImage(ctx, CGRectMake(0, 0, w, h), image);
    const uint8_t *rgba = CGBitmapContextGetData(ctx);
    copy_pixels(layer, init, rgba, w, h);
    CGContextRelease(ctx);
    return 0;
}

#else
// WIC objects are used only on the filter initialization thread.
typedef struct
{
    IWICImagingFactory *factory;
    IWICBitmapDecoder *decoder;
    IWICBitmapFrameDecode *frame;
    UINT width, height;
    int uninitialize;
} *watermark_image_t;

static void release_image(watermark_image_t img)
{
    if (img->frame) IWICBitmapFrameDecode_Release(img->frame);
    if (img->decoder) IWICBitmapDecoder_Release(img->decoder);
    if (img->factory) IWICImagingFactory_Release(img->factory);
    if (img->uninitialize) CoUninitialize();
    free(img);
}

static watermark_image_t load_image(const char *path, int limit)
{
    int len = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, NULL, 0);
    if (len < 4 || len > 32768)
        return NULL;
    WCHAR *name = calloc(len, sizeof(*name));
    watermark_image_t img = calloc(1, sizeof(*img));
    if (!name || !img)
    {
        free(name);
        free(img);
        return NULL;
    }
    GUID type;
    HRESULT hr = CoInitializeEx(NULL, COINIT_MULTITHREADED);
    img->uninitialize = SUCCEEDED(hr);
    if ((FAILED(hr) && hr != RPC_E_CHANGED_MODE) ||
        !MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, name, len) ||
        name[1] != L':' || (name[2] != L'\\' && name[2] != L'/') ||
        FAILED(CoCreateInstance(&CLSID_WICImagingFactory, NULL, CLSCTX_INPROC_SERVER,
                                &IID_IWICImagingFactory, (void **)&img->factory)) ||
        FAILED(IWICImagingFactory_CreateDecoderFromFilename(img->factory, name, NULL,
                   GENERIC_READ, WICDecodeMetadataCacheOnDemand, &img->decoder)) ||
        FAILED(IWICBitmapDecoder_GetContainerFormat(img->decoder, &type)) ||
        (!IsEqualGUID(&type, &GUID_ContainerFormatPng) &&
         !IsEqualGUID(&type, &GUID_ContainerFormatJpeg)) ||
        FAILED(IWICBitmapDecoder_GetFrame(img->decoder, 0, &img->frame)) ||
        FAILED(IWICBitmapFrameDecode_GetSize(img->frame, &img->width, &img->height)) ||
        !img->width || !img->height || (uint64_t)img->width * img->height > 64000000)
    {
        release_image(img);
        img = NULL;
    }
    free(name);
    return img;
}

#define image_width(img) ((img)->width)
#define image_height(img) ((img)->height)

static int rasterize(layer_t *layer, watermark_image_t img, hb_filter_init_t *init,
                     int w, int h)
{
    IWICFormatConverter *converter = NULL;
    IWICBitmapScaler *scaler = NULL;
    uint8_t *rgba = malloc((size_t)w * h * 4);
    int failed = !rgba ||
        FAILED(IWICImagingFactory_CreateFormatConverter(img->factory, &converter)) ||
        FAILED(IWICFormatConverter_Initialize(converter, (IWICBitmapSource *)img->frame,
                   &GUID_WICPixelFormat32bppPBGRA, WICBitmapDitherTypeNone, NULL, 0,
                   WICBitmapPaletteTypeCustom)) ||
        FAILED(IWICImagingFactory_CreateBitmapScaler(img->factory, &scaler)) ||
        FAILED(IWICBitmapScaler_Initialize(scaler, (IWICBitmapSource *)converter,
                                          w, h, WICBitmapInterpolationModeFant)) ||
        FAILED(IWICBitmapScaler_CopyPixels(scaler, NULL, w * 4, w * h * 4, rgba));
    if (!failed)
    {
        // WIC scaling uses premultiplied BGRA. Normalize the byte order
        // before the shared RGBA compositor unpremultiplies the pixels.
        for (size_t i = 0; i < (size_t)w * h * 4; i += 4)
        {
            uint8_t blue = rgba[i];
            rgba[i] = rgba[i + 2];
            rgba[i + 2] = blue;
        }
        copy_pixels(layer, init, rgba, w, h);
    }
    free(rgba);
    if (scaler) IWICBitmapScaler_Release(scaler);
    if (converter) IWICFormatConverter_Release(converter);
    return failed;
}
#endif

static int coordinate(int anchor, int space, int margin)
{
    margin = MIN(space, MAX(0, margin));
    return anchor == 1 ? space / 2 : anchor == 2 ? space - margin : margin;
}

static int prepare_layer(layer_t *layer, hb_dict_t *d, hb_filter_init_t *init,
                         double duration, size_t *remaining)
{
    int width = init->geometry.width, height = init->geometry.height;
    const char *path = hb_dict_get_string(d, "path");
    if (!path || !*path)
        return 1;
    watermark_image_t image = load_image(path, MAX(width, height));
    if (!image)
        return 1;
    double iw = image_width(image), ih = image_height(image);
    double scale = hb_dict_get_double(d, "scale") / 100.;
    double w = hb_dict_get_double(d, "width"), h = hb_dict_get_double(d, "height");
    // Size in display pixels, then map back to the final storage raster.
    hb_rational_t par = init->job->par;
    double pixel_width = par.num > 0 && par.den > 0 ? (double)par.num / par.den : 1.;
    if (hb_dict_get_bool(d, "relative"))
        w = width * pixel_width * scale;
    else
        w *= scale;
    h = hb_dict_get_bool(d, "lock") ? w * ih / iw :
        hb_dict_get_bool(d, "relative") ? h : h * scale;
    if (!(w > 0 && h > 0 && w <= 1e8 && h <= 1e8))
    {
        release_image(image);
        return 1;
    }
    w /= pixel_width;
    double fit = fmin(1., fmin(width / w, height / h));
    int xsize = MAX(1, (int)round(w * fit)), ysize = MAX(1, (int)round(h * fit));
    size_t pixels = (size_t)xsize * ysize;
    if (pixels <= *remaining && xsize <= width && ysize <= height)
    {
        *remaining -= pixels;
        layer->image = hb_frame_buffer_init(AV_PIX_FMT_YUVA444P, xsize, ysize);
        layer->alpha = malloc(pixels);
    }
    int failed = !layer->image || !layer->alpha ||
                 rasterize(layer, image, init, xsize, ysize);
    release_image(image);
    if (failed)
        return 1;

    int pos = hb_dict_get_int(d, "position");
    layer->image->f.x = coordinate(pos % 3, width - xsize, hb_dict_get_int(d, pos == 9 ? "x" : "marginX"));
    layer->image->f.y = coordinate(pos == 9 ? 0 : pos / 3, height - ysize, hb_dict_get_int(d, pos == 9 ? "y" : "marginY"));
    layer->start = hb_dict_get_bool(d, "entire") ? 0 : hb_dict_get_double(d, "start");
    layer->end = hb_dict_get_bool(d, "entire") ? duration : hb_dict_get_double(d, "end");
    layer->fade_in = hb_dict_get_double(d, "fadeIn");
    layer->fade_out = hb_dict_get_double(d, "fadeOut");
    layer->opacity = hb_dict_get_double(d, "opacity") / 100.;
    layer->last_gain = -1;
    return pos < 0 || pos > 9 || layer->start < 0 || layer->end <= layer->start ||
           layer->opacity < 0 || layer->opacity > 1 || layer->fade_in < 0 || layer->fade_out < 0;
}

static double job_duration(hb_job_t *job)
{
    if (job->start_at_preview)
        return job->title->duration / 90000.;
    if (job->pts_to_stop > 0)
        return job->pts_to_stop / 90000.;
    if (job->frame_to_stop > 0 && job->title->vrate.num)
        return (double)job->frame_to_stop * job->title->vrate.den / job->title->vrate.num;
    double ticks = 0;
    int end = MIN(job->chapter_end, hb_list_count(job->title->list_chapter));
    for (int i = MAX(job->chapter_start, 1) - 1; i < end; i++)
    {
        hb_chapter_t *chapter = hb_list_item(job->title->list_chapter, i);
        if (chapter)
            ticks += chapter->duration;
    }
    return (ticks > 0 ? ticks : job->title->duration) / 90000.;
}

static int watermark_init(hb_filter_object_t *filter, hb_filter_init_t *init)
{
    hb_value_t *layers = hb_dict_get(filter->settings, "layers");
    size_t count = hb_value_array_len(layers);
    if (!count || count > 64)
    {
        hb_error("Watermark requires between 1 and 64 layers");
        return 1;
    }
    hb_filter_private_t *pv = calloc(1, sizeof(*pv) + count * sizeof(layer_t));
    if (!pv)
        return 1;
    filter->private_data = pv;
#ifdef __APPLE__
    pv->blend = init->hw_pix_fmt == AV_PIX_FMT_VIDEOTOOLBOX ? hb_blend_vt : hb_blend;
#else
    pv->blend = hb_blend;
#endif
    hb_log("watermark: %zu layer(s), %s", count, pv->blend.name);
    if (pv->blend.init(&pv->blend, init->geometry.width, init->geometry.height,
                       init->pix_fmt, init->chroma_location, init->color_range, AV_PIX_FMT_YUVA444P))
        goto fail;
    double duration = job_duration(init->job);
    hb_job_t *job = init->job;
    int still = hb_dict_get_int(filter->settings, "preview");
    pv->still = still != 0;
    int index = still ? still : job->start_at_preview;
    if (index > 0)
    {
        int points = still ? job->title->preview_count : job->seek_points;
        int disc = job->title->type == HB_DVD_TYPE || job->title->type == HB_BD_TYPE;
        pv->offset = (index - 1 + disc) * (job->title->duration / 90000.) / (points + 1.);
    }
    size_t remaining = 32 * 1024 * 1024;
    for (int i = 0; i < count; i++)
    {
        hb_dict_t *d = hb_value_array_get(layers, i);
        if (prepare_layer(&pv->layers[pv->count++], d, init, duration, &remaining))
        {
            hb_error("Watermark %d: cannot load image or invalid size/timing. Check file access and settings.", i + 1);
            goto fail;
        }
    }
    return 0;
fail:
    watermark_close(filter);
    return 1;
}

static int watermark_work(hb_filter_object_t *filter, hb_buffer_t **in, hb_buffer_t **out)
{
    hb_filter_private_t *pv = filter->private_data;
    hb_buffer_t *frame = *in;
    *in = NULL;
    *out = frame;
    if (frame->s.flags & HB_BUF_FLAG_EOF)
        return HB_FILTER_DONE;
    // A scan JPEG has no timestamp. Its scan index is its only clock.
    double t = pv->offset + (pv->still ? 0. : frame->s.start / 90000.);
    for (int i = 0; i < pv->count; i++)
    {
        layer_t *l = &pv->layers[i];
        if (t < l->start || t >= l->end)
            continue;
        double factor = 1;
        if (l->fade_in > 0)
            factor = fmin(factor, (t - l->start) / l->fade_in);
        if (l->fade_out > 0)
            factor = fmin(factor, (l->end - t) / l->fade_out);
        int gain = lround(255 * factor * l->opacity);
        if (!gain)
            continue;
        hb_buffer_t *image = l->image;
        // A single static layer can reuse the existing Metal textures.
        // Multiple layers share one texture set and must upload in order.
        int changed = gain != l->last_gain;
        if (changed)
        {
            for (int y = 0; y < image->f.height; y++)
            {
                uint8_t *row = image->plane[3].data + y * image->plane[3].stride;
                for (int x = 0; x < image->f.width; x++)
                    row[x] = (l->alpha[y * image->f.width + x] * gain + 127) / 255;
            }
            l->last_gain = gain;
        }
        hb_buffer_list_t list = { 0 };
        hb_buffer_list_append(&list, image);
        *out = pv->blend.work(&pv->blend, *out, &list, changed || pv->count > 1);
        hb_buffer_list_rem_head(&list);
    }
    return HB_FILTER_OK;
}

hb_filter_object_t hb_filter_watermark =
{
    .id = HB_FILTER_WATERMARK,
    .enforce_order = 1,
    .name = "Watermark",
    .init = watermark_init,
    .work = watermark_work,
    .close = watermark_close,
};
#endif
