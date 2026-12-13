# Watermark branch history

## Windows 0.1.6

Normalize premultiplied WIC BGRA pixels to RGBA before compositing. Add Windows PNG and JPEG channel regression tests. macOS remains at 0.1.5.

## Kiwi Encoder 0.1.5 for Windows

- Add Video → Extract Source Preset on x86_64 and ARM64, including optional source format and dimensions, preview, save and JSON export.
- Identify new encodes with the Kiwi Encoder 0.1.5 writing application. Keep the 0.1.3 worker fix.
- Exercise installed WPF controls and re-import the exported preset on both Windows runners.

## Kiwi Encoder 0.1.5 macOS prerelease

Extract Source Preset now matches MKV and MP4 containers by default. Validate the proposed container before applying settings and use the native job setter to update tracks and the output extension.

## Kiwi Encoder 0.1.4 macOS prerelease

- Add source inspection, three encoding choices, preview testing and native preset save/export actions to Video.
- Flush pending settings refreshes before starting a movie preview.
- Set the output writing application to Kiwi Encoder 0.1.4 in the shared muxer. Update this value with the application version for future releases.

## Kiwi Encoder 0.1.3 Windows prerelease

- Fixed premature worker exit when Process Isolation is enabled. The worker monitors the owning process provided in HB_PID and no longer polls for HandBrake.exe.
- Added a Windows worker regression test with a 720p source, AAC and a 4000×2667 JPEG at 2% scale.

## Kiwi Encoder 0.1.2 Windows prerelease

- Added Windows x86_64 and ARM64 WPF installers with separate preferences and the Kiwi Encoder icon.
- Added editable watermark layers on the Filters tab and connected them to previews, job copies, presets and encoding.
- Moved the compositor to libhb/watermark.c and added a Windows Imaging Component decoder.
- Added architecture checks and Windows installation, encoding and startup tests. See [Windows instructions](WINDOWS.md).

## Kiwi Encoder 0.1.2 macOS prerelease

- Renamed the macOS app and localized interface to Kiwi Encoder and bundled the supplied cocktail icon.
- Assigned com.yethway.KiwiEncoder to the app and new identifiers to all four XPC workers. Settings, queues and application support data remain independent of earlier installations.
- Updated packaging, signing paths and icon verification for the new name.

## FrameMark 0.1.1 prerelease

- Corrected display proportions for watermarks and burned subtitle cues on anamorphic output.
- Updated app titles, menus, prompts, activity logs and localized interface strings to FrameMark. Retained upstream attribution.
- Added non-square-pixel preview and HEVC 10-bit tests and versioned disk image names.

## 2026-12-12

- Based the macOS branch on upstream tag 1.11.2, commit 9eb6c936803e8b071035b1a77662cb0db58441ea. Kept original copyright and license files.
- Added a macOS image compositor and Filters editor, per-layer scheduling, output-relative layout, preset import and queue serialization.
- Integrated still and movie preview paths, corrected the missing timestamp case and added support for hardware frames via the native Metal blender.
- Added bypass controls and cached unchanged alpha, thumbnail and single-layer texture data.
- Added CLI, HandBrakeKit and AppKit regression checks, a local disk image packaging script and developer and user documentation.

See ARCHITECTURE.md for the file map and TEST_REPORT.md for measured results and remaining validation.

## FrameMark 0.1.0 prerelease

- Separated the app, support directory and four worker identities from upstream HandBrake. Added the supplied purple WM icon and a link to fork releases.
- Built all ten Metal shaders locally, validated sandboxed queue restoration and compared a movie preview with encoded frames.
- Removed a redundant subtitle import path allocation found during the feature-length test.
- Added package identity and artwork checks, a source revision link and a SHA-256 sidecar.
