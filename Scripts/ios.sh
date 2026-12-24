#!/bin/bash
set -euo pipefail
sudo xcode-select -s /Applications/Xcode_16.4.app
xcodebuild -version
export HOMEBREW_NO_AUTO_UPDATE=1
command -v xcodegen || brew install xcodegen
xcodegen generate
