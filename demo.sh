#!/usr/bin/env bash
set -x
P=com.fleettrack.fleet_driver
adb install -r tmpapp/build/app/outputs/flutter-apk/app-debug.apk
adb shell settings put global hide_error_dialogs 1
adb shell settings put global window_animation_scale 0
adb shell settings put global transition_animation_scale 0
adb shell settings put global animator_duration_scale 1
adb shell pm grant $P android.permission.ACCESS_FINE_LOCATION || true
adb shell pm grant $P android.permission.ACCESS_COARSE_LOCATION || true
adb shell pm grant $P android.permission.POST_NOTIFICATIONS || true
adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS || true
adb shell nohup screenrecord --time-limit 170 --bit-rate 4000000 /sdcard/demo.mp4 >/dev/null 2>&1 &
sleep 2
adb shell date +%s.%N > t_launch.txt
adb shell monkey -p $P -c android.intent.category.LAUNCHER 1
mkdir -p stills
for i in $(seq 1 ${SHOTS:-50}); do
  sleep 3.5
  adb exec-out screencap -p > stills/s_$(printf %02d $i).png
done
sleep 5
adb logcat -d -t 300 > logcat.txt
adb pull /sdcard/demo.mp4 demo.mp4
