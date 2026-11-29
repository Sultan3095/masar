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
    <uses-permission android:name="android.permission.USE_BIOMETRIC"/>
    '''
s=s.replace("<application",perms+"<application",1)
open(p,"w").write(s)
PY
# local_auth needs the activity to be a FlutterFragmentActivity
python3 - <<'PYD'
import glob
for p in glob.glob("android/app/src/main/kotlin/**/MainActivity.kt", recursive=True):
    s = open(p).read()
    s = s.replace("import io.flutter.embedding.android.FlutterActivity",
                  "import io.flutter.embedding.android.FlutterFragmentActivity")
    s = s.replace(": FlutterActivity()", ": FlutterFragmentActivity()")
    open(p, "w").write(s)
PYD
if [ -f ios/Runner/Info.plist ]; then
python3 - <<'PY'
p="ios/Runner/Info.plist"
s=open(p).read()
add='''<key>NSLocationWhenInUseUsageDescription</key><string>Masar records your location during your shift for delivery tracking.</string>
<key>NSLocationAlwaysAndWhenInUseUsageDescription</key><string>Masar records your location during your shift, also when the screen is off.</string>
<key>UIBackgroundModes</key><array><string>location</string></array>
<key>NSFaceIDUsageDescription</key><string>Masar uses your fingerprint or face to unlock the app.</string>
'''
s=s.replace("</dict>\n</plist>",add+"</dict>\n</plist>")
open(p,"w").write(s)
PY
fi
