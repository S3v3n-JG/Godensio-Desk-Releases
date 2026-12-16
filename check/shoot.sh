#!/bin/bash
# Installs the test build, opens each screen, saves a picture of it, and notes any crash.
set -u
DEV=$1; OUT=shots; mkdir -p $OUT
P=com.godensio.launcher
adb install -r -g check/Godensio-test-build.apk || { echo "install failed" > $OUT/FAILED.txt; exit 1; }
adb shell pm grant $P android.permission.READ_CALENDAR 2>/dev/null
adb shell cmd package set-home-activity $P/.MainActivity 2>/dev/null
adb shell settings put global window_animation_scale 0
adb logcat -c
shot() { sleep 3; adb exec-out screencap -p > "$OUT/$1.png"; }
key() { adb shell input keyevent "$1"; sleep 1; }
open() { adb shell am start -W -n "$P/$1" > /dev/null; shot "$2"; key BACK; }

adb shell am start -W -n $P/.MainActivity > /dev/null; sleep 6; shot 01-start-first-run
key BACK; key HOME; shot 02-start
if [ "$DEV" = tv ]; then
  key DPAD_RIGHT; shot 03-tv-focus-right; key DPAD_DOWN; shot 04-tv-focus-down; key DPAD_CENTER; shot 05-tv-select; key HOME
fi
open .SettingsActivity 10-settings
open .ThemeStoreActivity 11-theme-store
open .PermissionsActivity 12-permissions
open ".DrawerActivity --ez search false" 13-app-list
# every theme on Start (touch screens only; the TV run covers the remote)
if [ "$DEV" != tv ]; then
  for t in "Godensio" "Liquid glass" "Neon City" "Metro" "Aero" "Calm" "Classroom" "Pro Dark" "XP" "Playful" "Godensio AI"; do
    adb shell am start -W -n $P/.ThemeStoreActivity > /dev/null; sleep 2
    python3 check/tap.py "$t" && { key HOME; shot "20-theme-${t// /-}"; }
  done
fi
adb logcat -d -b crash > $OUT/crashes.txt
[ -s $OUT/crashes.txt ] && echo "CRASHES FOUND" || echo "no crashes"
