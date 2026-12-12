#!/bin/sh
# Package a built macOS app with its original license and attribution.
set -eu
cd "$(dirname "$0")/.."
app=build/xroot/FrameMark.app
test -d "$app"
version=$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")
name="FrameMark-$version.dmg"
image="build/$name"
if test -e "$image" || test -e "$image.sha256"; then
    echo "Move the existing $image and checksum before packaging a new build." >&2
    exit 1
fi
codesign --verify --strict --deep "$app"
contents="$app/Contents"
test "$(plutil -extract CFBundleIdentifier raw "$contents/Info.plist")" = com.yethway.FrameMark
test "$(plutil -extract CFBundleIconFile raw "$contents/Info.plist")" = FrameMark
cmp macosx/FrameMark.icns "$contents/Resources/FrameMark.icns"
for suffix in "" 2 3 4; do
    plist="$contents/XPCServices/HandBrakeXPCService$suffix.xpc/Contents/Info.plist"
    test "$(plutil -extract CFBundleIdentifier raw "$plist")" = "com.yethway.FrameMarkXPCService$suffix"
done
stage=$(mktemp -d "$PWD/build/watermark-package.XXXXXX")
ditto "$app" "$stage/FrameMark.app"
cp LICENSE COPYING AUTHORS.markdown "$stage/"
printf '%s\n' "https://github.com/yethway-coding/HandBrake/tree/$(git rev-parse HEAD)" > "$stage/Source.txt"
hdiutil create -volname "FrameMark" -srcfolder "$stage" -format UDZO -fs HFS+ "$image"
hdiutil verify "$image"
cd build
shasum -a 256 "$name" > "$name.sha256"
shasum -a 256 -c "$name.sha256"
