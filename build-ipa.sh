#!/bin/bash
# Build MORPH IPA on a Mac (GitHub Actions macos-15-intel runner).
# Requires Xcode + XcodeGen (brew install xcodegen).
# Icon is stored in the repo as base64 text in AssetsB64/AppIcon.png.b64
# (binary files do not survive the snapshot push).
set -euo pipefail
cd "$(dirname "$0")"

# On failure, print the compiler error lines as ONE workflow annotation
# (%0A-encoded newlines) so the cause is visible without signing in to
# GitHub. GitHub shows at most ~10 annotations per step, so one encoded
# annotation with every 'error:' line beats 60 one-line annotations whose
# tail gets truncated away.
LOG="$(mktemp)"
report_failure() {
  code=$?
  if [ "$code" -ne 0 ]; then
    ERRORS="$(grep -E 'error:|BUILD FAILED|fatal error' "$LOG" | head -n 40 || true)"
    if [ -z "$ERRORS" ]; then ERRORS="$(tail -n 30 "$LOG")"; fi
    ENCODED="$(printf 'build-ipa.sh failed (exit %s)\n%s' "$code" "$ERRORS" | sed 's/%/%25/g; s/\r/%0D/g' | awk '{printf "%s%%0A", $0}')"
    echo "::error::$ENCODED"
  fi
}
trap report_failure EXIT
exec > >(tee -a "$LOG") 2>&1

# --- App icon ----------------------------------------------------------
ICON_SRC="$(mktemp -d)/AppIcon.png"
if [ -f AssetsB64/AppIcon.png.b64 ]; then
  if ! base64 -D -i AssetsB64/AppIcon.png.b64 -o "$ICON_SRC" 2>/dev/null; then
    base64 -d AssetsB64/AppIcon.png.b64 > "$ICON_SRC"
  fi
  echo "Decoded AppIcon.png from AssetsB64/"
else
  echo "WARNING: AssetsB64/AppIcon.png.b64 not found, generating placeholder icon." >&2
  python3 - "$ICON_SRC" <<'PYEOF'
import struct, sys, zlib
size = 1024
rows = []
for y in range(size):
    rows.append(b"\x00" + bytes([0, 0, 0]) * size)
raw = b"".join(rows)
def chunk(kind, data):
    return (struct.pack(">I", len(data)) + kind + data
            + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF))
png = (b"\x89PNG\r\n\x1a\n"
       + chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 2, 0, 0, 0))
       + chunk(b"IDAT", zlib.compress(raw))
       + chunk(b"IEND", b""))
with open(sys.argv[1], "wb") as fh:
    fh.write(png)
PYEOF
fi

ICON_DIR="Morph/Assets.xcassets/AppIcon.appiconset"
mkdir -p "$ICON_DIR"
for size in 1024 180 167 152 120 87 80 76 60 58 40 29; do
  sips -z "$size" "$size" "$ICON_SRC" --out "$ICON_DIR/icon-$size.png" >/dev/null
done

cat > "$ICON_DIR/Contents.json" <<'JSONEOF'
{
  "images" : [
    { "filename" : "icon-1024.png", "idiom" : "ios-marketing", "scale" : "1x", "size" : "1024x1024" },
    { "filename" : "icon-180.png", "idiom" : "iphone", "scale" : "3x", "size" : "60x60" },
    { "filename" : "icon-120.png", "idiom" : "iphone", "scale" : "2x", "size" : "60x60" },
    { "filename" : "icon-120.png", "idiom" : "iphone", "scale" : "3x", "size" : "40x40" },
    { "filename" : "icon-80.png", "idiom" : "iphone", "scale" : "2x", "size" : "40x40" },
    { "filename" : "icon-87.png", "idiom" : "iphone", "scale" : "3x", "size" : "29x29" },
    { "filename" : "icon-58.png", "idiom" : "iphone", "scale" : "2x", "size" : "29x29" },
    { "filename" : "icon-60.png", "idiom" : "iphone", "scale" : "3x", "size" : "20x20" },
    { "filename" : "icon-40.png", "idiom" : "iphone", "scale" : "2x", "size" : "20x20" },
    { "filename" : "icon-167.png", "idiom" : "ipad", "scale" : "2x", "size" : "83.5x83.5" },
    { "filename" : "icon-152.png", "idiom" : "ipad", "scale" : "2x", "size" : "76x76" },
    { "filename" : "icon-76.png", "idiom" : "ipad", "scale" : "1x", "size" : "76x76" },
    { "filename" : "icon-58.png", "idiom" : "ipad", "scale" : "2x", "size" : "29x29" },
    { "filename" : "icon-29.png", "idiom" : "ipad", "scale" : "1x", "size" : "29x29" },
    { "filename" : "icon-40.png", "idiom" : "ipad", "scale" : "2x", "size" : "20x20" }
  ],
  "info" : { "author" : "xcode", "version" : 1 }
}
JSONEOF
echo "AppIcon.appiconset generated in $ICON_DIR"

# --- Build -------------------------------------------------------------
xcodegen generate

xcodebuild -project Morph.xcodeproj \
  -scheme Morph \
  -configuration Release \
  -sdk iphoneos \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  build

APP="build/Build/Products/Release-iphoneos/Morph.app"
test -d "$APP"
test -x "$APP/Morph"
test -f "$APP/Assets.car"
echo "Asset catalog (icon) in bundle: $APP/Assets.car"
echo "Bundle ID: $(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Info.plist")"
echo "Version: $(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Info.plist") ($( /usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$APP/Info.plist"))"
file "$APP/Morph"

# Ad-hoc sign so installers that expect an existing signature (like the
# working Expressive Keys builds) can re-sign and install the app.
echo "Ad-hoc signing $APP"
codesign --force --deep --sign - --timestamp=none "$APP"
codesign --verify --deep --strict "$APP"
echo "Ad-hoc signature OK"

VERSION="2.0.0"
IPA="Morph-v${VERSION}.ipa"
rm -rf Payload "$IPA" Morph-v1.0.0.ipa
mkdir -p Payload
cp -R "$APP" Payload/
zip -r "$IPA" Payload >/dev/null
rm -rf Payload

# Тима's existing workflow publishes Morph-v1.0.0.ipa from release v1.0.0;
# ship the same v2.0.0 build under that asset name too so the publish
# step finds its file. The app inside is version 2.0.0 (2).
cp "$IPA" Morph-v1.0.0.ipa
ls -lh "$IPA" Morph-v1.0.0.ipa
echo "Done: $IPA (also copied to Morph-v1.0.0.ipa for the workflow)"
