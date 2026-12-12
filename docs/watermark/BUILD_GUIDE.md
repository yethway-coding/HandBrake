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

Use an existing valid CA bundle for SSL_CERT_FILE or leave it unset if Python already trusts the download hosts. Homebrew paths differ on Intel. Have ample space for Xcode caches, toolchains, downloaded archives and build intermediates. For a preset template change regenerate the embedded header with scripts/build-presets.sh before building.

The outputs are build/xroot/HandBrake.app, build/xroot/HandBrakeCLI and build/HandBrake.dmg. Packaging stops if the disk image exists. Move it first to retain that build. The staging directory under build contains the application, GPL notices, authors and branch link.

## Local build provenance

The Xcode Metal component download stalled. Both builds used the ten precompiled shader libraries from the installed Developer ID verified upstream 1.11.2 arm64 HandBrakeKit. The build used the arm64 slice, checked embedded library kernel names against this tag's shader sources and compiled the bin2c wrappers into the local build tree. No upstream shader source changed. These intermediates are excluded from Git. A clean rebuild needs the Metal toolchain. Clean source compilation of the Metal shaders was not verified here.

The application uses Xcode local ad hoc signing. No Developer ID Application identity was available. No notarization or public binary release was performed. For distribution, sign nested code and the application with an appropriate Developer ID, notarize and staple the distribution, verify Gatekeeper acceptance and provide corresponding source and license notices. Do not overwrite the installed upstream application during evaluation.
