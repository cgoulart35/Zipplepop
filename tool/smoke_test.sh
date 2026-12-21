#!/usr/bin/env bash
# Installs an APK on the connected emulator or phone, opens every toy, plays
# with it, and fails if a toy does not open or the app crashes.
# Screenshots go to build/smoke.
#
# Usage: tool/smoke_test.sh <apk> [number of the toy to start from, 1 to 8]
set -euo pipefail
# Some Android versions show button text in capitals.
shopt -s nocasematch
apk=$1
first=${2:-1}
app=io.github.cgoulart35.zipplepop
toys=(Bubbles Zipper Switches Spinner Blob Wheels Marbles Compass Glitter Cradle
  Textures Gears Keys Liquid "Pull cord" Sequins Safe Sand Chimes Orb
  Dominoes Pegs Velcro Magnet Coil Strings Abacus Mirrors Drums Lava
  Slime Tape Pen Ratchet Yo-yo "Singing bowl" Rainstick "Marble run" Scratch Padlock
  "Spinning top" "Kinetic sand" "Seat belt" Roulette "Spirit level" "Rainy window"
  Maraca "Snap bracelet" "Bubble wand" "Music box" "Circle maze" "Ping pong"
  Pinball Bowling Hoops Dice "Slide tiles" "Koi pond" Balloon Gyroscope
  "Apple peeler" "Veggie chopper" Toaster Popcorn "Cake icing" "Hammer and nails"
  "Hole punch" "Wax seal" Suitcase Bonsai "Rotary phone" "Cash register"
  "Vending machine" "Instant camera" "Gear stick" "Plug board" "Record player"
  "Flip board" Umbrella "Light beams" "Pottery wheel" Loom "Ink marbling"
  "Loop drawer" "Beat grid" Accordion "Toy railway" Pipes "Stone stack"
  "Card shuffler" "Claw machine" Digger "Water rings" "Skipping stones"
  "Paper plane" "Wind-up robot" "Nesting dolls" Dandelion Flytrap Hedgehog)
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

# Waits until something with this description is on screen.
see() {
  local screen
  for _ in 1 2 3 4 5 6; do
    screen=$(adb exec-out uiautomator dump /dev/tty 2> /dev/null || true)
    if [[ "$screen" == *"$1"* ]]; then
      return
    fi
    if [[ "$screen" == *"responding"* ]]; then
      echo "Closing a pop-up from another app"
      adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS > /dev/null
    fi
    sleep 1
  done
  adb exec-out screencap -p > "$out/missing.png"
  echo "Not on screen: $1"
  exit 1
}

# Taps the button with this description or text. It may have a second line.
tap_on() {
  see "$1"
  local box
  box=$(adb exec-out uiautomator dump /dev/tty 2> /dev/null |
    grep -ioE "(text|content-desc)=\"$1(&#10;[^\"]*)?\"[^>]*bounds=\"[^\"]*" | head -1 |
    grep -oE '[0-9]+,[0-9]+' | tr '\n' ',')
  local x1 y1 x2 y2
  IFS=, read -r x1 y1 x2 y2 _ <<< "$box"
  adb shell input tap $(((x1 + x2) / 2)) $(((y1 + y2) / 2))
}

# Only emulators can fake a tilt.
tilt() {
  adb emu sensor set acceleration "$1" < /dev/null > /dev/null 2>&1 ||
    echo "Could not tilt the device (normal on a real phone)"
}

# Slow emulators show "not responding" pop-ups for other apps.
adb shell settings put global hide_error_dialogs 1
adb install -r "$apk"
adb logcat -c
adb shell am start -W -n "$app/.MainActivity"
see "Looks and settings"
alive "on launch"
adb exec-out screencap -p > "$out/00-home.png"

size=$(adb shell wm size | tail -1 | grep -oE '[0-9]+x[0-9]+')
w=${size%x*} h=${size#*x}
column=$(((first - 1) % 2)) row=$(((first - 1) / 2))
adb shell input tap $((w * (1 + 2 * column) / 4)) $((h * (23 + 21 * row) / 100))
for i in $(seq 0 $((${#toys[@]} - 1))); do
  toy=${toys[$(((first - 1 + i) % ${#toys[@]}))]}
  next=${toys[$(((first + i) % ${#toys[@]}))]}
  echo "Opening $toy"
  see "Next toy: $next"
  adb shell input swipe $((w / 2)) $((h * 45 / 100)) $((w * 3 / 4)) $((h * 65 / 100)) 120
  adb shell input tap $((w / 2)) $((h / 2))
  tilt 4:8:3
  sleep 1
  alive "in $toy"
  adb exec-out screencap -p > "$out/${toy// /-}.png"
  tilt 0:9.8:0
  echo "Played $toy"
  adb shell input tap $((w - w / 14)) $((h * 85 / 1000))
done

adb shell input keyevent KEYCODE_HOME
sleep 2
adb shell am start -W -n "$app/.MainActivity"
sleep 2
alive "after coming back from the background"

tap_on "Back to all toys"
tap_on "Looks and settings"
sleep 1
tap_on "Background sound"
sleep 1
tap_on "Rain"
sleep 2
adb exec-out screencap -p > "$out/settings.png"
adb shell input keyevent KEYCODE_BACK
echo "Played rain"

tap_on "Pocket mode"
tap_on "Start"
# Android explains full screen the first time any app uses it.
tap_on "Got it"
sleep 2
adb shell input swipe $((w / 2)) $((h / 3)) $((w / 2)) $((h * 2 / 3)) 400
adb shell input keyevent KEYCODE_BACK
see "Pocket mode"
alive "in pocket mode"
adb exec-out screencap -p > "$out/pocket.png"
echo "Played pocket mode"

if adb logcat -d | grep -E "E flutter|FATAL EXCEPTION|Audio unavailable|[Ss]ound failed"; then
  echo "Errors were logged while playing."
  exit 1
fi
echo "Smoke test passed."
