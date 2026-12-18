#!/bin/bash
# Installs the test build, opens each screen, saves a picture of it, and notes any crash.
set -u
DEV=$1; OUT=shots/$DEV; mkdir -p $OUT
P=com.godensio.launcher
M=$P/.MainActivity
REPORT=$OUT/report.txt
adb install -r -g check/Godensio-test-build.apk || { echo "install failed" > $REPORT; exit 1; }
adb shell cmd package set-home-activity $M 2>/dev/null
adb shell settings put global window_animation_scale 0
adb shell settings put global transition_animation_scale 0
adb logcat -c
shot() { sleep 3; adb exec-out screencap -p > "$OUT/$1.png"; echo "shot $1 ($(stat -c%s "$OUT/$1.png") bytes)" >> $REPORT; }
key() { adb shell input keyevent "$1"; sleep 1; }
open() { adb shell am start -W -n $M --es godensio.open "$1" ${2:-} > /dev/null; shot "$3"; key BACK; }
home() { adb shell am start -W -n $M > /dev/null; sleep 2; }

home; sleep 4; shot 01-first-run
# the welcome steps: back out of them so Start shows
for i in 1 2 3 4 5 6; do key BACK; done
home; shot 02-start
if [ "$DEV" = tv ]; then
  key DPAD_RIGHT; shot 03-tv-focus-right; key DPAD_DOWN; shot 04-tv-focus-down; key DPAD_CENTER; shot 05-tv-select; home
fi
open settings "" 10-settings
open themes "" 11-theme-store
open permissions "" 12-permissions
open apps "" 13-app-list
open menu "" 14-start-menu
# the island, with a pretend food delivery sent the way any app can
adb shell am broadcast -a com.godensio.island.UPDATE -n $P/.IslandApi --es id test1 --es kind delivery --es title "Jollibee" --es text "Your rider is on the way" --es value "12 min" --ei stage 2 > /dev/null
home; sleep 2; shot 19-island
SZ=$(adb shell wm size | grep -o '[0-9]*x[0-9]*' | tail -1); W=${SZ%x*}
adb shell input tap $((W/2)) 60; sleep 2; shot 19b-island-open
adb shell am broadcast -a com.godensio.island.END -n $P/.IslandApi --es id test1 > /dev/null
open maker "" 15-theme-maker
open devices "" 16-devices
adb shell am start -W -n $M --es godensio.open sky --ez on true > /dev/null; sleep 3; home; shot 17-live-sky
adb shell am start -W -n $M --es godensio.open sky --ez on false > /dev/null; sleep 2
if [ "$DEV" = tablet ]; then
  adb shell am start -W -n $M --es godensio.open desktop --ez on true > /dev/null; sleep 3; home; shot 18-desktop
  adb shell am start -W -n $M --es godensio.open desktop --ez on false > /dev/null; sleep 2
fi
for t in godensio glass neon metro aero calm classroom pro xp playful ai; do
  adb shell am start -W -n $M --es godensio.open themes --es theme $t > /dev/null; sleep 2; key BACK
  home; shot "20-theme-$t"
done
adb logcat -d -b crash > $OUT/crashes.txt
if [ -s $OUT/crashes.txt ]; then echo "CRASHES FOUND" | tee -a $REPORT; head -40 $OUT/crashes.txt >> $REPORT; else echo "no crashes" | tee -a $REPORT; fi
# small JPEGs so the pictures can be read back from the results branch
if command -v convert > /dev/null; then for f in $OUT/*.png; do convert "$f" -resize 540x -quality 60 "${f%.png}.jpg" && rm "$f"; done; fi
exit 0
