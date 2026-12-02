#!/usr/bin/env bash
# Apply the iOS IPA build additions to a PhoneBox checkout.
#
#   ./apply-to-repo.sh /path/to/phonebox
#
# Adds: the app icon asset catalog, the ASSETCATALOG setting in project.yml, the ios-ipa
# GitHub Actions workflow, and build-ipa.sh at the repository root. Idempotent: running it
# twice is harmless. Use it after pulling upstream changes into an older clone.
set -euo pipefail

KIT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "${1:-.}" && pwd)"

die() { echo "error: $*" >&2; exit 1; }

[[ -f "$REPO/ios/PhoneBox/project.yml" ]] || die "$REPO does not look like a PhoneBox checkout (no ios/PhoneBox/project.yml)"

CATALOG="$REPO/ios/PhoneBox/PhoneBox/Assets.xcassets"
echo "==> copying the icon asset catalog"
mkdir -p "$CATALOG"
cp -R "$KIT/assets/AppIcon.appiconset" "$CATALOG/"
cp "$KIT/assets/Contents.json" "$CATALOG/Contents.json"

echo "==> enabling the app icon in project.yml"
python3 - "$REPO/ios/PhoneBox/project.yml" <<'PY'
import sys
path = sys.argv[1]
text = open(path).read()
if "ASSETCATALOG_COMPILER_APPICON_NAME" in text:
    print("    already present")
    raise SystemExit
anchor = "        PRODUCT_BUNDLE_IDENTIFIER: net.oxog.phonebox.ios\n"
if anchor not in text:
    sys.exit("error: could not find the settings block in project.yml")
text = text.replace(anchor, anchor + "        ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon\n", 1)
open(path, "w").write(text)
print("    added ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon")
PY

echo "==> installing the ios-ipa workflow"
mkdir -p "$REPO/.github/workflows"
cp "$KIT/workflows/ios-ipa.yml" "$REPO/.github/workflows/ios-ipa.yml"

echo "==> installing build-ipa.sh"
cp "$KIT/build-ipa.sh" "$REPO/build-ipa.sh"
chmod +x "$REPO/build-ipa.sh"

echo "==> done. Next:"
echo "    no Mac:  push the repository to GitHub, then Actions > ios-ipa > Run workflow"
echo "    on a Mac: ./build-ipa.sh   (brew install xcodegen first)"
