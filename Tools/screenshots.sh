#!/bin/bash
# Opens the built app on sample progress and photographs every page.
#   Tools/screenshots.sh boot                                        start a simulator early
#   Tools/screenshots.sh iphone|mac <build products> <output folder>
set -euo pipefail
target=$1
say() { echo "$(date +%T) $*"; }

# name | launch arguments
pages=(
  "tasks|-demo 24 -demoTime 1105"
  "lists|-demo 24 -demoTime 1105 -view lists"
  "medium|-demo 24 -demoTime 1105 -view medium"
  "long|-demo 24 -demoTime 1105 -view long"
  "goal|-demo 24 -demoTime 720 -goal tower"
  "calendar|-demo 24 -demoTime 1105 -tab calendar"
  "month|-demo 24 -demoTime 1105 -tab calendar -view month"
  "cottage|-demo 24 -demoTime 720 -tab cottage"
  "patch|-demo 24 -demoTime 720 -tab cottage -place garden"
  "shop|-demo 24 -demoTime 720 -tab cottage -view shop"
  "book|-demo 24 -demoTime 720 -tab cottage -view book"
  "settings|-demo 24 -demoTime 720 -tab cottage -you settings"
  "practice|-demo 24 -demoTime 720 -practice 1 -view long"
  "opening|-demo 24 -demoTime 1000 -intro 1"
  "neglected|-demo 24 -demoTime 720 -demoMissed 3"
  "tour|-demo 24 -demoTime 720 -tour 4"
  "welcome|-demo new"
)

if [ "$target" != mac ]; then
  device=$(xcrun simctl list devices available -j | python3 -c '
import json, sys
phones = [d for runtime, ds in sorted(json.load(sys.stdin)["devices"].items()) if "iOS" in runtime for d in ds if d["name"].startswith("iPhone")]
print(next((d for d in phones if d["state"] == "Booted"), phones[-1])["udid"])')
  if [ "$target" = boot ]; then xcrun simctl boot "$device"; say "starting $device"; exit; fi
fi

products=$2; out=$3; mkdir -p "$out"
if [ "$target" = iphone ]; then
  app="$products/Debug-iphonesimulator/Emberstead.app"
  id=$(/usr/libexec/PlistBuddy -c "Print CFBundleIdentifier" "$app/Info.plist")
  say "waiting for the simulator"; xcrun simctl bootstatus "$device" -b
  say "installing"; xcrun simctl install "$device" "$app"
  xcrun simctl status_bar "$device" override --time 9:41 --batteryState charged --batteryLevel 100 || true
fi

for page in "${pages[@]}"; do
  name=${page%%|*}; read -ra args <<< "${page#*|}"; say "$name"
  if [ "$target" = iphone ]; then
    xcrun simctl terminate "$device" "$id" 2>/dev/null || true
    xcrun simctl launch "$device" "$id" ${args[@]+"${args[@]}"}
    sleep 4
    xcrun simctl io "$device" screenshot "$out/iphone-$name.png"
  else
    "$products/Debug/Emberstead.app/Contents/MacOS/Emberstead" -ApplePersistenceIgnoreState YES ${args[@]+"${args[@]}"} & pid=$!
    sleep 4
    kill -0 "$pid" || { echo "The Mac app quit on the $name page"; exit 1; }
    screencapture -x "$out/mac-$name.png" || echo "No Mac screenshot for $name"
    kill -9 "$pid"; wait "$pid" 2>/dev/null || true
  fi
done
