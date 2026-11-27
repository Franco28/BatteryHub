#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ -d /Applications/Xcode.app/Contents/Developer ]]; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
echo "== Xcode =="
xcodebuild -version
echo "== SDKs =="
xcodebuild -showsdks
echo "== Targets =="
xcodebuild -list -project BatteryHub.xcodeproj
echo "== Simuladores disponibles =="
xcrun simctl list devices available
echo "== Dispositivos físicos visibles =="
xcrun devicectl list devices
