#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
xcodebuild -project BatteryHub.xcodeproj -scheme BatteryHub -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
xcodebuild -project BatteryHub.xcodeproj -scheme 'BatteryHub macOS' -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO build
xcodebuild -project BatteryHub.xcodeproj -scheme 'BatteryHub Watch App' -destination 'generic/platform=watchOS Simulator' CODE_SIGNING_ALLOWED=NO build
