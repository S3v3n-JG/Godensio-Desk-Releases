#!/bin/bash
# Runs on the virtual phone: Godensio Desk 1.4.0 and Song Mastering Desk side by side, then Song Mastering is opened and photographed.
set -x
mkdir -p shots
adb install -r gd.apk && echo "GODENSIO DESK INSTALLED" | tee -a shots/report.txt
adb install -r smd.apk && echo "SONG MASTERING DESK INSTALLED" | tee -a shots/report.txt || echo "SONG MASTERING DESK INSTALL FAILED" | tee -a shots/report.txt
adb shell pm list packages | grep godensio | tee -a shots/report.txt
adb logcat -c
adb shell monkey -p com.godensio.mastering -c android.intent.category.LAUNCHER 1
sleep 30
adb exec-out screencap -p > shots/1-open.png
adb shell dumpsys package com.godensio.mastering | grep -E "versionName|granted=" | tee -a shots/report.txt
adb shell input keyevent KEYCODE_BACK; sleep 3
adb shell monkey -p com.godensio.mastering -c android.intent.category.LAUNCHER 1; sleep 15
adb exec-out screencap -p > shots/2-reopen.png
adb shell dumpsys activity activities | grep -i "mResumedActivity\|topResumedActivity" | tee -a shots/report.txt
adb logcat -d > shots/logcat.txt
grep -E "FATAL EXCEPTION| E AndroidRuntime|Uncaught|INSTALL_FAILED" shots/logcat.txt | head -40 > shots/problems.txt
echo "problems: $(wc -l < shots/problems.txt)" | tee -a shots/report.txt
adb shell monkey -p com.godensio.desk -c android.intent.category.LAUNCHER 1; sleep 20
adb exec-out screencap -p > shots/3-godensio-desk-still-works.png
true
