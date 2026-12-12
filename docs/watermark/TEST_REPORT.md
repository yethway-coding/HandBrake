# Validation on 2026-12-12

Apple M2, arm64, macOS 26, Xcode 26.3. The unmodified 1.11.2 source and the custom build both used matching precompiled upstream Metal shaders as described in BUILD_GUIDE.md. The original app process launched and the CLI encoded 96 H.264 frames plus AAC before source changes. A custom application process also launched. Direct interaction with its windows was unavailable because Computer Use did not grant access.

## Results

| Exercise | Evidence and status |
| --- | --- |
| Disabled | Identical compressed video SHA-256 and size to the x264 baseline. |
| Transparent PNG and JPEG | Decoded pixels showed alpha and two overlays. Reversing the layers changed an overlap sample from RGB (0,0,252) to (125,0,126). |
| Position and size | Checked all nine anchors in one frame. Custom X/Y, width, 10 percent relative width, odd 61 px width, margins and a 90-degree rotation with crop, resize and four 20 px borders were exercised. |
| Timing and opacity | With 80 percent opacity, start 0.5, end 3.5 and 1 s fades, blue samples at 0.2, 1, 2, 3 and 3.8 s were 0, 99, 200, 99 and 0. |
| Hardware | VideoToolbox H.264, HEVC and 10-bit HEVC completed. Logs identified Apple AVE encoders. Both software-frame and full hardware paths ran. Metal logs reported Blend (VideoToolbox). A single cached layer was visible at 3 s. |
| Myanmar | HEVC VideoToolbox MP4 with transparent PNG, JPEG, UTF-8 SRT burn-in and AAC passthrough completed. A decoded frame showed the Myanmar line and both images. libass selected NotoSansMyanmar. Compressed audio SHA-256 matched the original CLI output. |
| HDR and streams | Synthetic PQ/BT.2020 HEVC 10-bit MKV retained bt2020nc, smpte2084, bt2020, 1000 nit mastering maximum, MaxCLL 1000 and MaxFALL 400. Two AAC passthrough tracks and soft SubRip remained. |
| Software and dimensions | x264 MP4, x265 10-bit MKV, 1280×720, 1920×1080, 3840×2160 and 2160×3840 outputs confirmed. |
| Still preview | First run missed the overlays because the scan JPEG had no valid PTS. Fixed and retested. The automated test compares two sample colors between a 1280×720 HBCore still and the restored job output with tolerance 24 per channel. |
| UI components | Instantiated the actual Filters nib and controller in a standalone AppKit harness. At 875 pt width the editor expanded from 20 to 174 pt and original controls began at y=188. The regression runner checks collapse, reopen and global bypass. |
| Presets and batch | CLI JSON import, HBFilters preset write/apply, independent copy, secure HBFilters and HBJob archives, two sequential HBCore jobs with different bypass states passed. The first batch harness crashed because it failed to rebind the copied job's weak title. Rebinding it as the queue worker does fixed the test. Local regression passed outside the development sandbox as well. |
| Missing and invalid file | Both returned initialization error 3 and no video output. |
| Cancellation | Sent SIGINT during a 4K x265 job. CLI exited 1 after shutdown with zero frames muxed. |
| Memory | macOS leaks --atExit reported zero leaked bytes in one two-layer CLI encode. No long-running GUI leak assessment. |
| Packaging | codesign deep strict verification and hdiutil verify passed. DMG SHA-256 is 1a540be64d3b84adbc6577b7784a7aa228dd346ea4d425977c3675e24ba48d44. |

## Matched short benchmark

Four seconds of 1280×720 testsrc2 at 24 fps with mono AAC, x264 fast CQ 22, no crop and AAC passthrough. Results are medians of three interleaved runs using /usr/bin/time -l. Throughput is 96 frames divided by elapsed time including startup and scan. CPU is user plus system time divided by wall time across cores. Peak RSS uses MiB. GPU values are separate averages from ioreg AGXAccelerator Device Utilization samples across three runs, including all desktop activity. They cannot isolate HandBrake GPU usage.

| Build | Wall s | fps | CPU % | System GPU % | Peak RSS MiB | Bytes | SSIM vs input |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Original | 0.98 | 97.96 | 205.1 | 6.12 | 385.59 | 1501266 | 0.971246 |
| Custom bypass | 0.97 | 98.97 | 207.2 | 6.15 | 383.02 | 1501266 | 0.971246 |
| Two layers | 1.05 | 91.43 | 197.1 | 6.64 | 388.69 | 1503281 | 0.965633 |

The SSIM comparison includes intentionally changed pixels. These brief synthetic runs cannot predict sustained performance or output size on a movie. For four extra geometry, order and anchor runs the sandbox denied the time utility access to kern.clockrate after encoding. libhb returned success and the resulting frames were decoded separately.

## Remaining coverage

No manual GUI file picker, drag interactions, complete app restart, sandboxed queue XPC permission retention, movie preview window, Intel Mac, GPU-less device, Dolby Vision, HDR10+, long VFR material, sustained thermal load, universal binary or notarized installation test. The standalone secure archive and preview tests do not cover those workflows. Mastering metadata retention does not validate color-managed HDR watermark luminance. The file picker uses the project's older allowedFileTypes API and a standalone compilation warns about deprecation. The package is an evaluation build.
