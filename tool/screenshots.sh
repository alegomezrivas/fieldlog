#!/usr/bin/env bash
# Takes the README screenshots on a running Android emulator or phone.
#
# Runs integration_test/screenshots_test.dart and, each time the test logs
# "SCREENSHOT <name>", captures the screen with adb. Capturing from the host
# includes the native map, which a capture from inside Flutter would miss.
#
# Usage: tool/screenshots.sh [output folder]   (default: docs/images)
set -uo pipefail

out="${1:-docs/images}"
raw="$(mktemp -d)"
mkdir -p "$out"

# Clean status bar: fixed time, full battery, no notifications.
adb shell settings put global sysui_demo_allowed 1
demo() { adb shell am broadcast -a com.android.systemui.demo -e command "$@" > /dev/null; }
demo enter
demo clock -e hhmm 1000
demo battery -e level 100 -e plugged false
demo network -e wifi show -e level 4 -e mobile hide
demo notifications -e visible false

adb logcat -c
flutter drive \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/screenshots_test.dart \
  --no-pub > "$raw/drive.log" 2>&1 &
drive=$!

taken=" "
capture_new() {
  for name in $(adb logcat -d -s flutter:I | grep -o 'SCREENSHOT [0-9a-z_]*' | awk '{print $2}'); do
    case "$taken" in *" $name "*) continue ;; esac
    adb exec-out screencap -p > "$raw/$name.png"
    taken="$taken$name "
    echo "Captured $name"
  done
}

while kill -0 "$drive" 2> /dev/null; do
  capture_new
  sleep 0.5
done
wait "$drive"
status=$?
capture_new
demo exit
cat "$raw/drive.log"

if [ "$status" -ne 0 ]; then
  echo "The tour failed." >&2
  exit "$status"
fi

# Smaller images for the README, and a GIF that shows them in turn.
for png in "$raw"/*.png; do
  convert "$png" -resize 360x "$out/$(basename "$png")"
done
ffmpeg -y -loglevel error -framerate 1/2 -pattern_type glob -i "$out/0*.png" \
  -vf "fps=10,scale=300:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=128[p];[b][p]paletteuse=dither=bayer" \
  "$out/tour.gif"
ls -l "$out"
