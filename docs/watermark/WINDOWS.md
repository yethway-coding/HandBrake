# Kiwi Encoder 0.1.3 for Windows

## Install

Use the x86_64 installer for a 64-bit Intel or AMD PC or the arm64 installer for a Windows on Arm PC. Install the matching [Microsoft .NET 10 Desktop Runtime](https://dotnet.microsoft.com/download/dotnet/10.0) first. The GUI is a framework-dependent WPF application. The installer requests elevation and adds a Start menu entry. The NSIS setup launcher is 32-bit. The enclosed GUI, worker and hb.dll must all be native to the indicated target. These builds have no Authenticode signature.

Settings are stored separately from HandBrake. Windows and macOS builds share the layer JSON format. They have different filesystem paths. Copy the image files and use Replace for each imported layer that points at another computer. A queue item records the path and options, not the image contents.

## Upgrade from 0.1.2

If a log reported that HandBrake.exe was no longer running while Kiwi Encoder remained open, the old worker looked for the wrong executable. Close Kiwi Encoder, install the matching Windows update and reopen the app. In Tools → Preferences → Advanced → Process Isolation, restore “Run each queued job in a separate worker process” if you disabled it as a workaround. Check for partial output before retrying. Other causes of an unexpected worker exit can also produce code -12.

## Use

1. Open a source and select a preset. Expand Watermark on the Filters tab.
2. Add a local PNG or JPEG. Select a layer to adjust it. Back draws it earlier and Forward draws it later. Disable all temporarily bypasses the list.
3. For Custom positioning, X and Y are output storage pixels. Anchored positions use margins. Lock ratio derives height from width. Relative sizing uses Scale as a percentage of output display width. Committing a numeric edit by leaving the text box refreshes the settings.
4. Enter times and fades in seconds. Clear Entire video for a custom interval with end greater than start. Check a short preview before starting a large queue.
5. Pick an available Windows encoder. Apple VideoToolbox is macOS-only. The Windows compositor blends on CPU. Hardware encode availability depends on the architecture, device and drivers. Import UTF-8 subtitles with Burn In and install a Myanmar font if needed.

## Build and verify

The Windows Build workflow cross-compiles libhb and HandBrakeCLI on Ubuntu. It uses the project's MinGW toolchains for x86_64 and aarch64, builds the WPF UI and worker with .NET SDK 10, and runs NSIS. The native build must include the Windows implementation in libhb/watermark.c. A stock hb.dll lacks the filter. Windows Imaging Component decodes drive-local images up to 64 megapixels. Network share paths and automatic EXIF orientation on Windows are unsupported.

On a Windows build machine with PowerShell 7, .NET SDK 10, Git and NSIS 3 on PATH, run the matching command from the repository root after acquiring the DLL built from this checkout.

```powershell
./win/CS/Package-Kiwi.ps1 -Rid x64 -Engine native/x64/hb.dll -Output build/x64
./win/CS/Package-Kiwi.ps1 -Rid arm64 -Engine native/arm64/hb_a64.dll -Output build/arm64
```

The script checks the PE headers of all three architecture-sensitive binaries. It bundles COPYING, LICENSE, the authors list and a source commit link. The workflow uses test/watermark/windows.ps1 on disposable matching Windows runners to exercise setup, CLI PNG compositing and app startup. It also calls the installed worker with the open GUI process ID and checks completion and shutdown. The script does not automate the graphical file picker or a full queue. See TEST_REPORT.md for the actual coverage.
