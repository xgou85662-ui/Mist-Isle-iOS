#!/bin/bash
set -euo pipefail
swiftc Mist/Address.swift Mist/DomainRules.swift Tests/main.swift -o "$RUNNER_TEMP/Checks"
"$RUNNER_TEMP/Checks"
plutil -lint Mist/Info.plist Mist/PrivacyInfo.xcprivacy
