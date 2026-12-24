#!/bin/bash
set -euo pipefail
mkdir -p "$RUNNER_TEMP/screens"
xcrun simctl list devices available
device="$(xcrun simctl list -j devices available | python3 -c '
import json, sys
devices = json.load(sys.stdin)["devices"]
pool = [device for key, entries in devices.items() if "iOS-18-" in key for device in entries if "iPhone" in device["name"]]
print(next((item for item in pool if item["name"]=="iPhone 16 Pro"),pool[0])["udid"])
')"
xcrun simctl boot "$device"
xcodebuild build -quiet -project Mist.xcodeproj -scheme Mist -configuration Debug \
    -destination "platform=iOS Simulator,id=$device" -derivedDataPath "$RUNNER_TEMP/sim" \
    CODE_SIGNING_ALLOWED=NO
xcrun simctl bootstatus "$device" -b
app=io.mistisle.browser
xcrun simctl install "$device" "$RUNNER_TEMP/sim/Build/Products/Debug-iphonesimulator/Mist.app"
dir="$(xcrun simctl get_app_container "$device" "$app" data)/Documents"
xcrun simctl status_bar "$device" override --time '9:41' --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4 || true
for screen in home privacy settings; do
    xcrun simctl launch --terminate-running-process "$device" "$app" --verify "--$screen" -AppleLanguages '(zh-Hans)' -AppleLocale zh_CN
    for count in {1..75}; do
        if [ -s "$dir/result.txt" ]; then break; fi
        sleep 1
    done
    sleep 2
    xcrun simctl io "$device" screenshot "$RUNNER_TEMP/screens/$screen.png"
    if [ ! -f "$dir/result.txt" ]; then echo "Test did not finish"; exit 1; fi
    mv "$dir/result.txt" "$RUNNER_TEMP/screens/$screen.txt"
    cat "$RUNNER_TEMP/screens/$screen.txt"
    grep '^PASS' "$RUNNER_TEMP/screens/$screen.txt"
done
