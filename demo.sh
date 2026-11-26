#!/usr/bin/env bash
set -x
P=com.fleettrack.fleet_driver
adb install -r tmpapp/build/app/outputs/flutter-apk/app-debug.apk
adb shell pm grant $P android.permission.ACCESS_FINE_LOCATION || true
adb shell pm grant $P android.permission.ACCESS_COARSE_LOCATION || true
adb shell pm grant $P android.permission.POST_NOTIFICATIONS || true
adb logcat -c
adb shell monkey -p $P -c android.intent.category.LAUNCHER 1
sleep 25
adb shell nohup screenrecord --time-limit 40 /sdcard/demo.mp4 >/dev/null 2>&1 &
sleep 3
adb exec-out screencap -p > shot1.png
adb shell input swipe 540 1500 540 900 400
sleep 3
adb shell input tap 1000 330
sleep 3
adb exec-out screencap -p > shot2.png
adb shell input tap 300 1900
sleep 3
adb shell input tap 1000 480
sleep 3
adb shell input tap 300 1900
sleep 3
adb shell input tap 860 2050
sleep 8
adb exec-out screencap -p > shot3.png
sleep 14
adb logcat -d -t 400 > logcat.txt
adb pull /sdcard/demo.mp4 demo.mp4
