# Building on macOS

Use the fork branch feature/watermark based on upstream 1.11.2. This checkout already has origin and upstream. For a fresh checkout use the commands below from the desired parent directory.

```sh
git clone --branch feature/watermark https://github.com/yethway-coding/HandBrake.git HandBrake
cd HandBrake
git remote add upstream https://github.com/HandBrake/HandBrake.git
```

Use full Xcode, its command line tools, a working Metal compiler, Python 3, Rust, Cargo and the upstream build dependencies. The local build used Xcode 26.3, Apple M2, Python 3.13, Homebrew and the release-sandbox configuration. The editor and compositor add system frameworks only. The regression runner uses an external ffmpeg with libx264. HandBrake itself uses its own contrib libraries.

```sh
brew install autoconf automake libtool meson nasm cargo-c cmake ninja pkg-config
xcodebuild -downloadComponent MetalToolchain
xcrun metal -v
export SSL_CERT_FILE=/opt/homebrew/etc/ca-certificates/cert.pem
export CMAKE_POLICY_VERSION_MINIMUM=3.5
./configure
make -C build -j6
python3 test/watermark/run.py
scripts/package-watermark.sh
```

On Apple Silicon with an Apple AVE HEVC encoder run `python3 test/watermark/run.py --videotoolbox` for the additional hardware test. It compares a subtitle region with a control encode, checks both image layers and compares copied AAC payloads. Check glyph shapes separately in Movie Preview.

Use an existing valid CA bundle for SSL_CERT_FILE or leave it unset if Python already trusts the download hosts. Homebrew paths differ on Intel. Have ample space for Xcode caches, toolchains, downloaded archives and build intermediates. For a preset template change regenerate the embedded header with scripts/build-presets.sh before building.

The Apple Silicon outputs are `build/xroot/Kiwi Encoder.app`, `build/xroot/HandBrakeCLI`, `build/KiwiEncoder-0.1.2.dmg` and `build/KiwiEncoder-0.1.2.dmg.sha256`. Use a clean checkout of the release tag `kiwi-encoder-v0.1.2` for the prerelease. Packaging refuses to overwrite a disk image or checksum. The staging directory contains the application, GPL notices, authors and a link to the checked-out commit. Commit source changes before packaging.

```sh
codesign --verify --deep --strict --verbose "build/xroot/Kiwi Encoder.app"
(cd build && shasum -a 256 -c KiwiEncoder-0.1.2.dmg.sha256)
hdiutil verify build/KiwiEncoder-0.1.2.dmg
```

## Local build provenance

The initial baseline and prototype used precompiled upstream 1.11.2 arm64 shaders while the Metal component download stalled. After installing MetalToolchain 17C7003j, all ten shader objects were rebuilt from the checkout with Apple metal 32023.864 and metallib. The Kiwi Encoder build uses these locally compiled shaders, including the existing HandBrake blend kernel. No external shader binaries are required for a clean build with the toolchain installed.

This evaluation build uses Xcode ad hoc signing. No Developer ID Application identity was available. Gatekeeper may block the downloaded app. A production distribution still requires signing nested code and the application with an appropriate Developer ID, notarizing, stapling and checking Gatekeeper acceptance. Include corresponding source and license notices.
