# Kiwi Encoder 0.1.3 Windows worker fix on 2026-12-13

## Windows 0.1.6

[Build and tests](https://github.com/yethway-coding/HandBrake/actions/runs/49098173465) on x64 and ARM64. Decoded scaled 240×240 PNG and JPEG color bars in 80×80 watermarks. Interior RGB samples differed from pure primaries by at most four levels. A transparent logo red sample near (199,0,0) decoded as (1,0,193) on 0.1.5 and (193,7,4) on 0.1.6 on both architectures. Verified all 120 logo and 960 JPEG worker frames for watermark presence. Source preset export and HEVC reimport passed. Summary and Preview share the native filter, but their screen colors were not independently measured.

## Kiwi Encoder 0.1.5 for Windows

[Installer builds](https://github.com/yethway-coding/HandBrake/actions/runs/49054930733) used the [native CLI and libhb artifacts](https://github.com/yethway-coding/HandBrake/actions/runs/49053222670) from fe2f29c. No native changes followed. The [final smoke run](https://github.com/yethway-coding/HandBrake/actions/runs/49056027591) reused those same installers on Windows Server 2025 x64 and Windows 11 ARM64. Earlier Save As automation selected a list item with a duplicate automation ID and then checked the wrong path. The corrected test uses the Save button and the proposed filename.

- Verified native PE architecture of GUI, worker and hb.dll and tested both installer archives.
- Installed, opened HEVC Main 10 MKV, selected Video, inspected CRF 23, applied MKV and checked .mkv destination. Exported JSON via WPF, checked av_mkv, x265_10bit, RF 23 and ultrafast, then encoded a two-second 640×360 HEVC 10-bit Matroska file with the Windows CLI.
- On both runners, the five-second PNG test produced 120 frames and the 720p JPEG worker test produced 960 frames with AAC. Checked watermark pixels on every frame of the downloaded MP4 files. MediaInfo reported Kiwi Encoder 0.1.5 on all six downloaded outputs.
- Tested the managed reader against x264, x265, missing SEI, unsupported depth and invalid options. Also tested a local 2592×1080 Main 10 movie with that reader and used its settings for a ten-second macOS CLI encode.
- No Windows GPU, full movie, manual preset library persistence or ten-second WPF preview test. Installers are unsigned.

## Kiwi Encoder 0.1.5 on Apple Silicon

With an MKV source and an MP4 job, opting out retained MP4. With the default checkbox enabled, Summary switched to MKV and the file extension changed to .mkv. MediaInfo identified the 240-frame preview as Matroska written by Kiwi Encoder 0.1.5. Native playback prompted for an external player. GUI JSON export contained av_mkv and CLI reimport produced a 2.069-second Main 10 Matroska file. The source inspection regression test passed with MKV and MP4 fixtures.

## Kiwi Encoder 0.1.4 on Apple Silicon

- Isolated app copy with a temporary bundle ID. Used the Video tab on a 2592×1080 x265 Main 10 MKV. Extracted RF 23 and estimated Ultrafast. After correcting queued preview refresh cancellation, Match and VideoToolbox each produced 240 frames and a 10.026-second MP4. Exported JSON via the GUI and reimported with the CLI for a 2.026-second Main 10 encode.
- Checked MP4 and MKV with pymediainfo 7.0.1. Both general tracks reported writing_application equal to Kiwi Encoder 0.1.4. MKV separately reported Lavf62.3.102.
- Compiled test/watermark/source-preset.m against build/xroot/HandBrakeKit.framework and ran with x265 RF23, untagged VT HEVC and x264 RF22 samples. Checks passed including invalid and non-local input rejection.
- No full movie run, Intel Mac, Windows, sandboxed file permissions or native preset library persistence test for this change.

The 0.1.2 CLI and startup tests missed a worker lifecycle fault. The worker polled for HandBrake.exe every five seconds. With KiwiEncoder.exe open the check incorrectly stopped the job and the GUI reported -12. InstanceWatcher now subscribes to the exit of the process identified by HB_PID. ApiRouter avoids calling StopEncode on a completed, disposed instance.

- [Short worker test](https://github.com/yethway-coding/HandBrake/actions/runs/49027446757) passed on Windows x64 and ARM64. The installed worker stayed alive across a 12-second check with the GUI open and exited on GUI closure.
- [Windows packages and 720p test](https://github.com/yethway-coding/HandBrake/actions/runs/49027524097) used 1b252aa and unchanged CLI and DLL artifacts from 49018296411. Both installed hb.dll hashes matched the corresponding 0.1.2 engines. GUI and worker hashes changed. The normal Windows workflow builds all components from source.
- On both platforms the worker ran with AllowDisconnectedWorker false, x264 medium Main 3.1 RF 21, AAC, and a synthetic 4000×2667 white JPEG at 2% with 16 px margins. Each 1280×720 output had 960 video frames and 40 seconds of AAC. FFmpeg checks of the top-right white region and nearby black background passed on every frame. The CLI PNG check also passed for both 120-frame clips.
- Tests used the installed worker API with the open GUI PID. They did not click through queue submission, use the original movie or image, or test a full-length encode. Windows signing is outstanding.

# Kiwi Encoder 0.1.2 Windows validation on 2026-12-13

[Build and tests](https://github.com/yethway-coding/HandBrake/actions/runs/49018296411) used a894a55. Earlier builds exposed a Windows path escape error and missing Rust synchronization imports. After those fixes all seven jobs passed.

- Cross-compiled CLI and engine for x86_64 and ARM64. Built both .NET 10 WPF packages. Extracted each NSIS archive and checked GUI, worker and engine PE headers (0x8664 and 0xaa64 respectively), licensing files, source link presence and SHA-256. Setup uses an x86 launcher.
- Windows Server 2025 x64 and Windows 11 Arm runners silently installed their respective packages. Each GUI presented a responsive Kiwi Encoder window and closed. This checks startup only.
- The matching CLI encoded a five-second 640×360 black sample with an 80×80 PNG using x264. Both logs reported one watermark and zero decoder errors. Decoded all 120 frames per output locally with FFmpeg. Each frame had over 1,000 grayscale samples above 35, all within the top-left 110×110 region. First-frame bounds were x 7–71 and y 7–73 inclusive on both.
- The shared compositor also passed the macOS VideoToolbox regression suite during the port.

Windows GUI file selection, preview, interactive queue, batch, worker encoding, Myanmar subtitle rendering, hardware acceleration, long-duration use, uninstall and Authenticode signing remain unverified or outstanding. Windows results do not establish parity with all macOS scenarios.

# Kiwi Encoder 0.1.2 validation on 2026-12-13

Built the Apple Silicon app and opened a synthetic 1080p clip. Checked the running application menu, About panel, scan completion and independent support directory. The packaged app contains KiwiEncoder.icns and its localized strings contain neither previous product name. The original copyright notice remains in the application metadata. The packaging script checked the app identity, four XPC identifiers, bundled icon bytes and code signature. Disk image verification and SHA-256 checks passed.

The VideoToolbox regression command passed, including Myanmar burn-in, anamorphic sizing and still preview. The feature-length and GUI queue results below belong to earlier versions. The new identity has no automatic settings or queue migration. Developer ID signing, notarization and Intel testing remain outstanding.

# FrameMark 0.1.1 validation on 2026-12-12

Reproduced the stretch on the 0.1.0 binary using 1920×1080 storage, 2592×1080 display and a 27:20 pixel aspect ratio. Before the fix the square measured 162×162 in storage, yielding about 219×162 on display. The corrected 120×162 storage overlay displays at 162×162. The Myanmar SRT cue measured 193×41 in storage, about 261×41 on display versus 259×41 on the square-pixel reference. Both CPU and VideoToolbox blending gave the same bounds with HEVC 10-bit. A synthetic PGS square also measured 162×162 after display scaling at a gray threshold of 127.

The expanded test/watermark/run.py --videotoolbox suite passed for 1:1, 27:20 and 4:5, including a 2592×1080 HBCore preview. During test development the preview harness initially reused the wrong fixture and then picked automatic storage dimensions. Explicit 1920×1080 storage and separate fixtures resolved those assertions. Checked packaged localization values with plutil. No old app name remained in the inspected strings. Checked the signature, disk image and SHA-256. These tests used synthetic inputs, not a full episode. No new long-duration test or full manual UI walkthrough for this patch. The distribution limitations below still apply.

# FrameMark 0.1.0 validation on 2026-12-12

Apple M2, arm64, macOS 26, Xcode 26.3. This prerelease uses ten locally compiled Metal libraries. The first prototype measurements below used precompiled libraries.

## Application and queue

AppleScript and System Events drove the actual sandboxed GUI. Opened a source, selected a PNG through the Filters file picker, checked its path and thumbnail and picked an output folder. Queued one top-right PNG at full opacity. Changed opacity to 65 percent and added a bottom-left JPEG for the next job. Confirmed independent queue snapshots, quit, relaunched and resumed two pending jobs through XPC. The low-space guard initially paused work. Both jobs finished after space was available.

A separate queue encoded complete online copies of [Big Buck Bunny](https://archive.org/details/BigBuckBunny_328) at 416×240, 14,314 frames and [Elephants Dream](https://archive.org/details/ElephantsDream) at 640×360, 15,691 frames. Both completed without decoder errors. Checked top-right and bottom-right logos in decoded frames. These were short films.

Compared a five-second movie preview of Elephants Dream against its output using FFmpeg SSIM on the 128×128 region at (496, 216). At 0.5, 1, 2 and 3 seconds SSIM was 1.000000. At 4 seconds it was 0.999011. This samples one static layer and does not establish exact preview parity on all sources.

## Feature-length CLI validation

[Internet Archive source](https://archive.org/details/Night.Of.The.Living.Dead_1080p), NightOfTheLivingDead_PS3.mp4, MD5 7b04baa71fb6bbed0a79d1a19d68bf4c, 1920×1080 H.264, 137,928 frames, 5752.81 seconds, AAC stereo. Used one 128 px PNG at 75 percent opacity, top right with 32 and 28 px margins. Burned a UTF-8 Myanmar test cue from 0.2 to 3.8 seconds with NotoSansMyanmar. The test cue covers only the opening. Kept AAC passthrough and Apple AVE HEVC VideoToolbox speed encoding, single pass with VFR, no crop.

With hardware decoding and Metal blending at 1050 kb/s target the job took 475.99 seconds, averaged 293.36 fps and produced 830,165,037 bytes. The logo was visible at 2, 2700 and 5740 seconds and the subtitle at 2 seconds. FFmpeg decoded the whole output successfully. The HandBrake H.264 decoder logged one error near 104.896 seconds and output had 137,927 frames. A short upstream CLI control reproduced the error with hardware decoding. Software decoding avoided it. The source decoded cleanly with FFmpeg.

A retry stopped at the test harness free-space threshold. A leaks snapshot found a 32-byte subtitle path allocation. Fixed ownership in libhb/hb_json.c and reran test/watermark/run.py successfully. A sandboxed worker snapshot during the separate GUI batch reported zero leaked bytes. These are point-in-time samples.

The final pass used software H.264 decoding, CPU blending and hardware HEVC encoding at 850 kb/s target. The two passes have different bitrate targets and are not matched benchmarks. The CLI averaged 289.51 fps and the monitoring script recorded 480.88 seconds including polling. Sampled RSS peaked at 426.86 MiB at five-second sampling intervals. Early and late leaks snapshots both reported zero leaked bytes.

The output was 686,462,215 bytes, 5752.810333 seconds, HEVC 1920×1080 with 137,928 frames and zero H.264 or AAC decoder errors. The sync estimate of 137,929 was one above the actual input frame count. AAC passthrough retained 269,662 of 269,663 packets. The output started around 21 ms and its compressed payload SHA-256 matched the input after excluding the first 32-byte packet. Checked the Myanmar line and logo at 2 seconds and the logo at 2700 and 5740 seconds.

The optional --videotoolbox regression also passed. It checks changed pixels in the subtitle region against a separate no-subtitle control, samples both layers, checks Apple AVE HEVC selection and compares copied AAC hashes against a bypass job.

## Distribution

Verified the app identifier, four XPC identifiers and bundled icon. hdiutil verify, SHA-256 verification and deep strict code signature verification of the mounted app passed. The disk image includes source revision a1b0506 in Source.txt. Later test and documentation changes do not change the binary. DMG SHA-256 is 5db90c073f07db161a877d6bc4627aeb28c8f7bbb44a13ae5adf04049a56f975. Signing is ad hoc. Developer ID signing and notarization remain outstanding.

## Remaining coverage

Intel, a device without Metal, Dolby Vision, HDR10+, long VFR inputs, drag interactions, multi-day stability, several feature-length films in one queue and notarized installation remain unverified. The tests do not measure thermal throttling or establish color-managed HDR logo luminance. The picker uses the deprecated allowedFileTypes API.

---

# Earlier HandBrake prototype validation on 2026-12-12

Apple M2, arm64, macOS 26, Xcode 26.3. The unmodified 1.11.2 source and the custom build both used matching precompiled upstream Metal shaders during the initial toolchain download stall. The original app process launched and the CLI encoded 96 H.264 frames plus AAC before source changes. A custom application process also launched. Direct interaction with its windows was unavailable because Computer Use did not grant access.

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
