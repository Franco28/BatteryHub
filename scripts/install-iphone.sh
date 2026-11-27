#!/bin/bash
set -euo pipefail
if [[ $# -ne 1 ]]; then
  echo "Uso: $0 <UDID-o-nombre-del-iPhone>" >&2
  exit 2
fi
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
device="$1"
derived="$PWD/.device-build"
xcodebuild -project BatteryHub.xcodeproj -scheme BatteryHub -destination 'generic/platform=iOS' -derivedDataPath "$derived" -allowProvisioningUpdates build
app="$derived/Build/Products/Debug-iphoneos/BatteryHub.app"
if [[ ! -d "$app" ]]; then
  echo "No se encontró el bundle compilado: $app" >&2
  exit 1
fi
xcrun devicectl device install app --device "$device" "$app"
