#!/bin/sh
# Checks the iOS widget on a Mac, without Xcode or a simulator:
#   1. all its Swift files compile (against the macOS SDK)
#   2. it shows the same feast as the app on every day of 2026-2045
#   3. every text fits, at every widget size
#   4. every word stands out from its background, in the light and in the dark look
#   5. optional: ./run.sh out.png 2027-01-06 ... draws those days, in both looks
set -e
cd "$(dirname "$0")/../.."
W=ios/OrthodoxyWidget
B=$(mktemp -d)
trap 'rm -rf "$B"' EXIT
swiftc -typecheck -parse-as-library -target arm64-apple-macos14 $W/*.swift &
compiled=$!
.fvm/flutter_sdk/bin/dart tool/ios_widget_check/dump.dart 2026 2045 > "$B/app" &
dumped=$!
swiftc -O -target arm64-apple-macos14 -o "$B/check" $W/ChurchCalendar.swift $W/FeastView.swift tool/ios_widget_check/main.swift
wait $compiled; wait $dumped
"$B/check" fit > "$B/fit" &
fitted=$!
"$B/check" dump 2026 2045 > "$B/widget"
diff "$B/app" "$B/widget"
echo "$(wc -l < "$B/app" | tr -d ' ') days: the widget agrees with the app"
wait $fitted || { cat "$B/fit"; exit 1; }
cat "$B/fit"
"$B/check" colors
if [ -n "$1" ]; then "$B/check" draw "$@"; fi
