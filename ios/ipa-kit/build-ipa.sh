#!/usr/bin/env bash
# Build the PhoneBox iOS app into an .ipa, on a Mac with Xcode 16+.
#
#   ./build-ipa.sh              -> dist/PhoneBox-<version>-unsigned.ipa  (re-sign before installing)
#   DEVELOPMENT_TEAM=AB12CD34EF ./build-ipa.sh --signed
#                               -> dist/PhoneBox.ipa                    (signed with your own team)
#
# The Xcode project is generated from ios/PhoneBox/project.yml, exactly like the upstream CI
# builds it; this script only adds the device build and the Payload/*.app -> .ipa packaging.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
IOS_DIR="$REPO_ROOT/ios/PhoneBox"
VERSION="$(grep -m1 'CFBundleShortVersionString' "$IOS_DIR/project.yml" | sed 's/.*"\(.*\)".*/\1/')"
VERSION="${VERSION:-0.1.0}"
SIGNED=0
[[ "${1:-}" == "--signed" ]] && SIGNED=1

die() { echo "error: $*" >&2; exit 1; }

[[ "$(uname -s)" == "Darwin" ]] || die "this build needs macOS (Xcode); use .github/workflows/ios-ipa.yml on GitHub instead"
command -v xcodebuild >/dev/null || die "xcodebuild not found; install Xcode 16 or newer"
if ! command -v xcodegen >/dev/null; then
  die "xcodegen not found; run: brew install xcodegen"
fi

cd "$IOS_DIR"
echo "==> generating the Xcode project"
xcodegen generate

if [[ "$SIGNED" == "1" ]]; then
  [[ -n "${DEVELOPMENT_TEAM:-}" ]] || die "set DEVELOPMENT_TEAM to your 10-character Apple team id"
  echo "==> archiving for a device (team $DEVELOPMENT_TEAM)"
  rm -rf build dist
  xcodebuild \
    -project PhoneBox.xcodeproj \
    -scheme PhoneBox \
    -configuration Release \
    -sdk iphoneos \
    -destination 'generic/platform=iOS' \
    -archivePath build/PhoneBox.xcarchive \
    -allowProvisioningUpdates \
    DEVELOPMENT_TEAM="$DEVELOPMENT_TEAM" \
    CODE_SIGN_STYLE=Automatic \
    archive

  cat > build/ExportOptions.plist <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key><string>development</string>
  <key>teamID</key><string>${DEVELOPMENT_TEAM}</string>
  <key>signingStyle</key><string>automatic</string>
  <key>stripSwiftSymbols</key><true/>
  <key>compileBitcode</key><false/>
</dict>
</plist>
PLIST

  echo "==> exporting the signed .ipa"
  mkdir -p dist
  xcodebuild -exportArchive \
    -archivePath build/PhoneBox.xcarchive \
    -exportOptionsPlist build/ExportOptions.plist \
    -exportPath dist \
    -allowProvisioningUpdates
  echo "==> done:"; ls -lh dist/*.ipa
  echo "    install with Xcode (Window > Devices and Simulators) or Apple Configurator 2."
  exit 0
fi

echo "==> building Release for a device, unsigned"
rm -rf build dist
xcodebuild \
  -project PhoneBox.xcodeproj \
  -scheme PhoneBox \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  build

APP="build/Build/Products/Release-iphoneos/PhoneBox.app"
[[ -f "$APP/Info.plist" ]] || die "no Info.plist in $APP"
[[ -f "$APP/PhoneBox" ]] || die "no executable in $APP"
[[ -f "$APP/www/index.html" ]] || die "the panel was not copied into $APP/www (check the post-build script)"
[[ -f "$APP/PanelShim.js" ]] || die "PanelShim.js missing from $APP"

echo "==> packaging Payload/PhoneBox.app into an .ipa"
rm -rf Payload dist
mkdir -p Payload dist
cp -R "$APP" Payload/
# -y keeps the .framework symlinks intact, -r recurses, -q is quiet
zip -qry "dist/PhoneBox-${VERSION}-unsigned.ipa" Payload
rm -rf Payload

lipo -info "$APP/PhoneBox" || true
echo "==> done: dist/PhoneBox-${VERSION}-unsigned.ipa ($(du -h "dist/PhoneBox-${VERSION}-unsigned.ipa" | cut -f1))"
echo "    unsigned: re-sign it for your own Apple ID before installing"
echo "    (Sideloadly / AltStore / ESign / i4Tools 爱思助手)."
