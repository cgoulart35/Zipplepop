#!/usr/bin/env bash
# Installs an APK on the connected emulator or phone, opens every toy, plays
# with it, and fails if the app crashes. Screenshots go to build/smoke.
set -euo pipefail
apk=$1
app=io.github.cgoulart35.zipplepop
out=build/smoke
mkdir -p "$out"
# A dead emulator makes adb wait forever, so give up instead.
adb_path=$(type -P adb)
adb() { timeout 60 "$adb_path" "$@"; }
trap 'adb logcat -d > "$out/logcat.txt"' EXIT

alive() {
  if ! adb shell pidof "$app" > /dev/null; then
    echo "The app crashed: $1"
    adb logcat -d -b crash | tail -50
    exit 1
  fi
}

# Only emulators can fake a tilt.
tilt() {
  adb emu sensor set acceleration "$1" < /dev/null > /dev/null 2>&1 ||
    echo "Could not tilt the device (normal on a real phone)"
}

adb install -r "$apk"
adb logcat -c
adb shell am start -W -n "$app/.MainActivity"
sleep 8
alive "on launch"
adb exec-out screencap -p > "$out/00-home.png"

size=$(adb shell wm size | tail -1 | grep -oE '[0-9]+x[0-9]+')
w=${size%x*} h=${size#*x}
# Open the first toy, then step through the rest with the Next button.
adb shell input tap $((w / 4)) $((h / 6))
sleep 2
for i in $(seq -w 1 10); do
  adb shell input swipe $((w / 2)) $((h * 45 / 100)) $((w * 3 / 4)) $((h * 65 / 100)) 120
  adb shell input tap $((w / 2)) $((h / 2))
  tilt 4:8:3
  sleep 1
  echo "Played toy $i"
  alive "in toy $i"
  adb exec-out screencap -p > "$out/$i-toy.png"
  tilt 0:9.8:0
  adb shell input tap $((w - w / 14)) $((h * 85 / 1000))
  sleep 1
done

adb shell input keyevent KEYCODE_HOME
sleep 2
adb shell am start -W -n "$app/.MainActivity"
sleep 2
alive "after coming back from the background"
if adb logcat -d | grep -E "E flutter|FATAL EXCEPTION|Audio unavailable"; then
  echo "Errors were logged while playing."
  exit 1
fi
echo "Smoke test passed."
