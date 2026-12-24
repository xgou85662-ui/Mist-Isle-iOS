#!/bin/bash
set -euo pipefail
xcodebuild archive -quiet -project Mist.xcodeproj -scheme Mist -configuration Release \
    -destination 'generic/platform=iOS' -archivePath "$RUNNER_TEMP/Mist.xcarchive" \
    CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO
mkdir -p "$RUNNER_TEMP/out/Payload"
ditto "$RUNNER_TEMP/Mist.xcarchive/Products/Applications/Mist.app" "$RUNNER_TEMP/out/Payload/Mist.app"
cd "$RUNNER_TEMP/out"
zip -qry Mist-1.0-unsigned.ipa Payload
unzip -tq Mist-1.0-unsigned.ipa
test -e Payload/Mist.app/Info.plist
test -e Payload/Mist.app/PeterLowe.txt
test -s Payload/Mist.app/Assets.car
xcrun assetutil --info Payload/Mist.app/Assets.car > "$RUNNER_TEMP/asset-list.json"
for name in Lagoon Mark; do grep -F "\"$name\"" "$RUNNER_TEMP/asset-list.json"; done
test -e Payload/Mist.app/PrivacyInfo.xcprivacy
test -x Payload/Mist.app/Mist
if unzip -Z1 Mist-1.0-unsigned.ipa | grep -E '(_CodeSignature/|embedded.mobileprovision)'; then exit 1; fi
if codesign --verify Payload/Mist.app 2>/dev/null; then exit 1; fi
plutil -p Payload/Mist.app/Info.plist
lipo Payload/Mist.app/Mist -verify_arch arm64
shasum -a 256 Mist-1.0-unsigned.ipa > Mist-1.0-unsigned.sha256
cat Mist-1.0-unsigned.sha256
