#!/bin/bash
set -euo pipefail
sudo xcode-select -s /Applications/Xcode_26.6.app
xcodebuild -version
export HOMEBREW_NO_AUTO_UPDATE=1
command -v xcodegen || brew install xcodegen
xcodegen generate
