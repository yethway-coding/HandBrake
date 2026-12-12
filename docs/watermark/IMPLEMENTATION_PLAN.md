# Watermark implementation plan

Base development on HandBrake 1.11.2 at 9eb6c93. Preserve existing numeric filter IDs and built-in defaults.

1. Register one ordered macOS libhb filter after geometry, subtitle rendering, color and encoder format conversion. Decode PNG and JPEG with ImageIO once per layer, scale premultiplied pixels, convert to straight YUVA and use HandBrake's subtitle blender. Reject unusable layers at job initialization. No active layer means no filter.
2. Extend HBFilters with immutable snapshots. Place an AppKit editor below the existing controls inside the Filters view. Use an ordered layer selector, a file panel and bounded numeric controls. Feed the enabled snapshot through HBJob+HBJobConversion.
3. Include the filter in hb_get_preview before display rescaling. Use scan positions for stills and time offsets for movie previews. Preserve the existing movie subtitle pipeline.
4. Persist through HBFilters copying, secure coding, preset template and preset import. Keep sandbox authorizations local. Check old presets, invalid images, batch copies and restore.
5. Test CPU blending with software and VideoToolbox encoders. Evaluate the native Metal blender separately for hardware frames. Avoid changing bitrate, audio, HDR metadata or frame cadence.
6. Compare matched original and modified CLI encodes, inspect decoded pixels and streams and test the actual app. Record failures and unavailable coverage separately. Package an arm64 application and disk image and document the build.

## Implementation outcome

The editor shipped above the existing controls in a scrolling Filters view to keep the collapsed Watermark row visible. The macOS product is FrameMark. See TEST_REPORT.md for the measured coverage and distribution limits.
