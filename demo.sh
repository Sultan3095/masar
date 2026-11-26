#!/usr/bin/env bash
set -x
adb install -r tmpapp/build/app/outputs/flutter-apk/app-debug.apk
adb shell pm grant com.fleettrack.fleet_driver android.permission.ACCESS_FINE_LOCATION || true
adb shell pm grant com.fleettrack.fleet_driver android.permission.POST_NOTIFICATIONS || true
adb shell nohup screenrecord --time-limit 30 /sdcard/demo.mp4 >/dev/null 2>&1 &
sleep 2
adb shell monkey -p com.fleettrack.fleet_driver -c android.intent.category.LAUNCHER 1
sleep 8
# open the menu of stop 1, then close it, then open stop 2 menu
adb shell input tap 980 420
sleep 3
adb shell input keyevent 4
sleep 2
adb shell input tap 980 560
sleep 3
adb shell input keyevent 4
sleep 2
# start shift (button bottom right)
adb shell input tap 850 2150
sleep 6
wait || true
sleep 12
adb pull /sdcard/demo.mp4 demo.mp4
