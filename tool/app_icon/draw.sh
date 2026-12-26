#!/bin/bash
# Draws the app's icon from icon.html and puts every size in ios/ and android/. Needs Google Chrome.
set -euo pipefail
cd "$(dirname "$0")/../.."
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
shot() { timeout 40 "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless --user-data-dir="$T/$1" --hide-scrollbars --force-device-scale-factor=1 \
  --window-size=1024,1024 --virtual-time-budget=3000 --default-background-color="$2" --screenshot="$T/$1.png" "file://$PWD/tool/app_icon/icon.html#$1" 2>/dev/null; }
shot full ffffffff; shot front 00000000
size() { ffmpeg -loglevel error -y -i "$1" -vf "scale=$2:$2:flags=lanczos" -frames:v 1 -pix_fmt "$3" "$4"; }
for f in ios/Runner/Assets.xcassets/AppIcon.appiconset/*.png; do
  n=$(basename "$f" .png); n=${n#Icon-App-}; pt=${n%%x*}; times=${n##*@}
  size "$T/full.png" "$(awk "BEGIN{print $pt*${times%x}}")" rgb24 "$f"   # the App Store refuses an icon with transparency
done
A=android/app/src/main/res
for d in mdpi:1 hdpi:1.5 xhdpi:2 xxhdpi:3 xxxhdpi:4; do
  size "$T/full.png" "$(awk "BEGIN{print 48*${d#*:}}")" rgb24 "$A/mipmap-${d%:*}/ic_launcher.png"
  size "$T/front.png" "$(awk "BEGIN{print 108*${d#*:}}")" rgba "$A/mipmap-${d%:*}/ic_launcher_front.png"
done
