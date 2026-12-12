# Image watermarks for macOS

## File map and execution

| Files | Responsibility |
| --- | --- |
| macosx/HBFiltersViewController.m, HBWatermarkEditor.h and HBWatermarkEditor.m | Wrap the original nib in a scroll view and present the editor above its unchanged contents. The native open panel returns a local image. |
| macosx/HBFilters.h and HBFilters.m | Copy immutable arrays of flat dictionaries, handle undo, global bypass, preset coding, secure archive coding and local file access. Post HBFiltersChangedNotification to the existing preview cache observer. |
| macosx/HBJob+HBJobConversion.m, HBRemoteCore.m | Pass enabled layers via hb_add_filter_dict and provide file permissions to the remote worker through its bookmark channel. |
| macosx/HandBrake.xcodeproj/project.pbxproj | Compile the editor and link system ImageIO in the CLI and framework. |
| libhb/handbrake/common.h, internal.h and libhb/common.c | Append HB_FILTER_WATERMARK to keep existing filter IDs stable. Register the object on Apple targets. |
| libhb/watermark.c | Own the decoded image planes, layout, gain envelope and blend context per filter instance. ImageIO on macOS and Windows Imaging Component on Windows feed the same geometry and timing code. |
| libhb/platform/macosx/vt_common.c, vt_common.h and blend_vt.m | Check for a Metal device when considering a full hardware pipeline. |
| libhb/hb.c, work.c | Include still preview processing and fail encode initialization on invalid active images. |
| libhb/preset.c, preset/preset_template.json, libhb/handbrake/preset_builtin.h | Preserve extra fields when cleaning presets. Support CLI import on macOS. |
| test/watermark/run.py, model.m and preview.m | Exercise the CLI, AppKit editor, HandBrakeKit archive, batch and image preview. |
| scripts/package-watermark.sh | Verify the application, make a disk image and calculate its checksum. |

## Kiwi Encoder packaging and isolation

The Xcode project, macosx/Info.plist.m4 and KiwiEncoder.icns define the product and icon. The app identifier is com.yethway.KiwiEncoder. HBQueue and HBRemoteCore select com.yethway.KiwiEncoderXPCService and its numbered siblings 2 through 4. HBUtilities uses the Kiwi Encoder support directory. Existing upstream queues stay separate.

HBAppDelegate, HBPreferencesController, MainMenu.xib, Preferences.xib and HandBrake.entitlements route users to fork releases and remove the upstream updater integration. The macosx module files, hbsign and pkg/darwin/module.rules follow the new product path. The package script checks all five identities and compares the bundled icon with the source.

In libhb/hb_json.c, the subtitle import helper copies the filename while the JSON still owns the string. Avoiding a second allocation eliminates the leaked import path seen in the long test.

## Configuration

PictureWatermarks is a JSON array encoded in a preset string so nested fields survive the preset template cleaner. PictureWatermarksDisabled is a boolean. Empty or absent fields produce the upstream behavior. Each layer holds an absolute path, enabled flag, source pixel dimensions iw/ih, position 0–8 in row-major order or 9 for custom, x/y, marginX/marginY, width/height, scale, lock, relative, opacity, entire, start/end and fadeIn/fadeOut. Times are seconds. Queue snapshots contain settings and paths. The app stores read-only security-scoped bookmarks in local defaults, separate from exported presets. On another Mac replace inaccessible images. A queue snapshot does not freeze image bytes.

## Frame processing

The renderer runs after rotation, subtitle rendering, crop/scale, sharpening, padding, colorspace and any ordered format conversion. The still preview adds its display scaling and RGB conversion afterward. The same job conversion feeds the movie preview. There is no watermark filter on a bypassed job.

ImageIO decodes the oriented image once per filter initialization. Core Graphics scales premultiplied sRGB pixels before conversion to straight alpha and 8-bit YUVA444P using the output matrix. The video frame retains its own depth. The subtitle blend objects handle chroma subsampling and writable buffers. Each job owns a private compositor and layer storage. Each visible layer is blended separately, back to front. Gain changes regenerate the alpha plane from the original alpha. A single static Metal overlay reuses its textures. Concurrent jobs share no mutable filter state.

The output clock uses frame PTS divided by 90,000. The interval includes start and excludes end. Overlapping fades use the smaller gain. Whole-video fade-out uses chapter duration, frame-rate-based duration or the selected PTS range. Scan JPEGs lack PTS, so stills and movie starts use the scan seek fraction. Approximation errors are possible on VFR, trimmed and keyframe-seeked material.

A software frame uses hb_blend, including when VideoToolbox is selected for encoding. Hardware frames use hb_blend_vt. Lack of a Metal device rejects the full hardware filter path without replacing the encoder. A later initialization failure aborts the job. The existing filter-loop cleanup releases the compositor, unmodified alpha arrays and frame buffers.

## Boundaries

The compositor caps the layer count at 64 and the sum of rendered layer areas at 33,554,432 pixels per filter. Oversized layers shrink to fit. Anchors and custom positions clamp to the output raster. Non-square-pixel display scaling happens after composition. HDR image brightness is not color-managed to a target display luminance. Static HDR metadata tests do not establish Dolby Vision or HDR10+ correctness.

## Non-square pixels in 0.1.1

The watermark compositor sizes the logo in display space and divides its width by job PAR before fitting and placing it in the storage frame. Relative width uses display width. Custom coordinates and margins retain their existing storage units.

libhb/rendersub.c renders subtitles earlier in the chain. It accounts for the ratio of horizontal to vertical scaling from the cropped, rotated frame to the resized content, excluding padding. It applies the inverse display stretch through libass and adjusts bitmap cue width around its center relative to source PAR. Soft subtitle streams remain player-controlled. ASS scripts with explicit LayoutRes or styling can impose their own geometry.
