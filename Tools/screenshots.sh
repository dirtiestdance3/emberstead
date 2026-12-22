#!/bin/bash
# Opens the built app on sample progress and photographs every page.
#   Tools/screenshots.sh <build products folder> <output folder>
set -euo pipefail
products=$1; out=$2; mkdir -p "$out"

# name | launch arguments
pages=(
  "today|-demo 24 -demoTime 1105 -tab today"
  "today-timeline|-demo 24 -demoTime 1105 -tab today -view timeline"
  "calendar-day|-demo 24 -demoTime 1105 -tab calendar -view Day"
  "calendar-week|-demo 24 -demoTime 1105 -tab calendar -view Week"
  "calendar-month|-demo 24 -demoTime 1105 -tab calendar -view Month"
  "trails|-demo 24 -demoTime 720 -tab trails"
  "homestead|-demo 24 -demoTime 720 -tab homestead"
  "shop|-demo 24 -demoTime 720 -tab homestead -view shop"
  "coach|-demo 24 -demoTime 720 -tab coach"
  "progress|-demo 24 -demoTime 720 -tab coach -view progress"
  "settings|-demo 24 -demoTime 720 -tab coach -view settings"
  "welcome|"
)

device=$(xcrun simctl list devices available -j | python3 -c '
import json, sys
phones = [d for runtime, ds in sorted(json.load(sys.stdin)["devices"].items()) if "iOS" in runtime for d in ds if d["name"].startswith("iPhone")]
print(phones[-1]["udid"])')
app="$products/Debug-iphonesimulator/Emberstead.app"
id=$(/usr/libexec/PlistBuddy -c "Print CFBundleIdentifier" "$app/Info.plist")
xcrun simctl bootstatus "$device" -b
xcrun simctl install "$device" "$app"
for page in "${pages[@]}"; do
  name=${page%%|*}; read -ra args <<< "${page#*|}"
  xcrun simctl terminate "$device" "$id" 2>/dev/null || true
  xcrun simctl launch "$device" "$id" ${args[@]+"${args[@]}"}
  sleep 5
  xcrun simctl io "$device" screenshot "$out/iphone-$name.png"
done

mac="$products/Debug/Emberstead.app/Contents/MacOS/Emberstead"
for page in "${pages[@]}"; do
  name=${page%%|*}; read -ra args <<< "${page#*|}"
  "$mac" ${args[@]+"${args[@]}"} & pid=$!
  sleep 5
  kill -0 "$pid" || { echo "The Mac app quit on the $name page"; exit 1; }
  screencapture -x "$out/mac-$name.png" || echo "No Mac screenshot for $name"
  kill "$pid"; wait "$pid" 2>/dev/null || true
done
