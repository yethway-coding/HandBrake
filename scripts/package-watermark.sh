#!/bin/sh
# Package a built macOS app with its original license and attribution.
set -eu
cd "$(dirname "$0")/.."
app=build/xroot/HandBrake.app
image=build/HandBrake.dmg
test -d "$app"
if test -e "$image"; then
    echo "Move the existing $image before packaging a new build." >&2
    exit 1
fi
codesign --verify --strict --deep "$app"
stage=$(mktemp -d "$PWD/build/watermark-package.XXXXXX")
ditto "$app" "$stage/HandBrake.app"
cp LICENSE COPYING AUTHORS.markdown "$stage/"
printf '%s\n' 'https://github.com/yethway-coding/HandBrake/tree/feature/watermark' > "$stage/Source.txt"
hdiutil create -volname "HandBrake Watermark" -srcfolder "$stage" -format UDZO -fs HFS+ "$image"
hdiutil verify "$image"
shasum -a 256 "$image"
