#!/bin/sh
# Construit Admissions.app (Intel + Apple Silicon). Sur un Mac : xcode-select --install puis ./construire.sh
set -e
cd "$(dirname "$0")"
APP=build/Admissions.app
rm -rf build && mkdir -p $APP/Contents/MacOS $APP/Contents/Resources
for a in arm64 x86_64; do
  clang -target $a-apple-macos12.0 -fobjc-arc -O2 -framework Cocoa -framework WebKit main.m -o build/Admissions-$a
done
lipo -create build/Admissions-arm64 build/Admissions-x86_64 -output $APP/Contents/MacOS/Admissions
cp Info.plist $APP/Contents/ && printf 'APPL????' > $APP/Contents/PkgInfo
mkdir -p build/AppIcon.iconset
for s in 16 32 128 256 512; do
  sips -s format png -z $s $s ../icon-512.png --out build/AppIcon.iconset/icon_${s}x${s}.png >/dev/null
  d=$((s*2)); sips -s format png -z $d $d ../icon-512.png --out build/AppIcon.iconset/icon_${s}x${s}@2x.png >/dev/null
done
iconutil -c icns build/AppIcon.iconset -o $APP/Contents/Resources/AppIcon.icns
codesign --force --deep --sign - $APP
echo "OK : $APP"
