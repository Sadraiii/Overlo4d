#!/usr/bin/env bash
# Temporary: run.sh <scheme> <simulator platform> <device name pattern> <bundle id> <page>...
set -euo pipefail
scheme=$1 platform=$2 pattern=$3 bundle=$4
shift 4
xcodebuild build -project Shots.xcodeproj -scheme "$scheme" -configuration Release \
  -destination "generic/platform=$platform Simulator" -derivedDataPath "dd-$scheme" CODE_SIGNING_ALLOWED=NO \
  > "$scheme.log" 2>&1 || { grep -E -A8 "error:" "$scheme.log" | head -120; exit 1; }
udid=$(xcrun simctl list devices available | grep -E "$pattern" | tail -1 | grep -oE "[0-9A-F-]{36}")
xcrun simctl boot "$udid"
xcrun simctl bootstatus "$udid" -b
xcrun simctl install "$udid" "$(find "dd-$scheme/Build/Products" -maxdepth 2 -name "$scheme.app" | head -1)"
mkdir -p shots-out
wait=45
for page in "$@"; do
  SIMCTL_CHILD_SHOT_PAGE=$page xcrun simctl launch --terminate-running-process "$udid" "$bundle"
  sleep "$wait"
  wait=12
  xcrun simctl io "$udid" screenshot "shots-out/$scheme-$page.png"
done
