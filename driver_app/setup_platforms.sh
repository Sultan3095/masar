#!/usr/bin/env bash
# Run in CI after `flutter create`. Adds location permissions.
set -e
M=android/app/src/main/AndroidManifest.xml
python3 - <<'PY'
import re
p="android/app/src/main/AndroidManifest.xml"
s=open(p).read()
perms='''<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE"/>
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE_LOCATION"/>
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
    <uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.WAKE_LOCK"/>
    '''
s=s.replace("<application",perms+"<application",1)
open(p,"w").write(s)
PY
if [ -f ios/Runner/Info.plist ]; then
python3 - <<'PY'
p="ios/Runner/Info.plist"
s=open(p).read()
add='''<key>NSLocationWhenInUseUsageDescription</key><string>Masar records your location during your shift for delivery tracking.</string>
<key>NSLocationAlwaysAndWhenInUseUsageDescription</key><string>Masar records your location during your shift, also when the screen is off.</string>
<key>UIBackgroundModes</key><array><string>location</string></array>
'''
s=s.replace("</dict>\n</plist>",add+"</dict>\n</plist>")
open(p,"w").write(s)
PY
fi
