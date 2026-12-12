# Watermark branch history

## 2026-12-12

- Based the macOS branch on upstream tag 1.11.2, commit 9eb6c936803e8b071035b1a77662cb0db58441ea. Kept original copyright and license files.
- Added a macOS image compositor and Filters editor, per-layer scheduling, output-relative layout, preset import and queue serialization.
- Integrated still and movie preview paths, corrected the missing timestamp case and added support for hardware frames via the native Metal blender.
- Added bypass controls and cached unchanged alpha, thumbnail and single-layer texture data.
- Added CLI, HandBrakeKit and AppKit regression checks, a local disk image packaging script and developer and user documentation.

See ARCHITECTURE.md for the file map and TEST_REPORT.md for measured results and remaining validation.
