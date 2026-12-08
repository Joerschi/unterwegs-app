#!/usr/bin/env bash
# Ergänzt das von `flutter create` erzeugte Android-Projekt um Berechtigungen,
# Health-Connect-Einträge, App-Namen, FragmentActivity und minSdk.
set -euo pipefail
M=android/app/src/main/AndroidManifest.xml

python3 - "$M" <<'PY'
import sys, re
p = sys.argv[1]
s = open(p, encoding="utf-8").read()
if "ACCESS_FINE_LOCATION" not in s:
    perms = """
    <uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE"/>
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE_LOCATION"/>
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
    <uses-permission android:name="android.permission.WAKE_LOCK"/>
    <uses-permission android:name="android.permission.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS"/>
    <uses-permission android:name="android.permission.READ_MEDIA_IMAGES"/>
    <uses-permission android:name="android.permission.READ_MEDIA_VISUAL_USER_SELECTED"/>
    <uses-permission android:name="android.permission.ACCESS_MEDIA_LOCATION"/>
    <uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" android:maxSdkVersion="32"/>
    <uses-permission android:name="android.permission.USE_BIOMETRIC"/>
    <uses-permission android:name="android.permission.health.READ_STEPS"/>
    <uses-permission android:name="android.permission.health.READ_EXERCISE"/>
    <uses-permission android:name="android.permission.health.READ_DISTANCE"/>
    <uses-permission android:name="android.permission.health.READ_TOTAL_CALORIES_BURNED"/>
    <uses-permission android:name="android.permission.health.READ_HEALTH_DATA_HISTORY"/>
    <uses-permission android:name="android.permission.health.READ_EXERCISE_ROUTES"/>
"""
    s = re.sub(r'(<manifest[^>]*>)', r'\1' + perms, s, count=1)
    s = re.sub(r'android:label="[^"]*"', 'android:label="Unterwegs"', s, count=1)

    # Health Connect: Begründung für die Berechtigung (in der MainActivity)
    rationale = """
            <intent-filter>
                <action android:name="androidx.health.ACTION_SHOW_PERMISSIONS_RATIONALE"/>
            </intent-filter>
        </activity>"""
    s = s.replace("</activity>", rationale, 1)

    alias = """
        <activity-alias
            android:name="ViewPermissionUsageActivity"
            android:exported="true"
            android:targetActivity=".MainActivity"
            android:permission="android.permission.START_VIEW_PERMISSION_USAGE">
            <intent-filter>
                <action android:name="android.intent.action.VIEW_PERMISSION_USAGE"/>
                <category android:name="android.intent.category.HEALTH_PERMISSIONS"/>
            </intent-filter>
        </activity-alias>
    </application>
    <queries>
        <package android:name="com.google.android.apps.healthdata"/>
        <intent>
            <action android:name="androidx.health.ACTION_SHOW_PERMISSIONS_RATIONALE"/>
        </intent>
    </queries>"""
    s = s.replace("</application>", alias, 1)
open(p, "w", encoding="utf-8").write(s)
PY

# Health Connect und Fingerabdruck brauchen eine FlutterFragmentActivity
for F in $(find android/app/src/main -name 'MainActivity.kt' -o -name 'MainActivity.java'); do
  sed -i 's/io\.flutter\.embedding\.android\.FlutterActivity/io.flutter.embedding.android.FlutterFragmentActivity/; s/: FlutterActivity()/: FlutterFragmentActivity()/; s/extends FlutterActivity/extends FlutterFragmentActivity/' "$F"
  echo "--- $F ---"; cat "$F"
done

for G in android/app/build.gradle.kts android/app/build.gradle; do
  [ -f "$G" ] || continue
  sed -i -E 's/minSdk( =|) flutter\.minSdkVersion/minSdk\1 26/; s/minSdkVersion flutter\.minSdkVersion/minSdkVersion 26/' "$G"
done

echo "--- AndroidManifest ---"; cat "$M"
echo "--- minSdk ---"; grep -n -i "minsdk" android/app/build.gradle* || true

# --- Startbildschirm-Widget „Tour starten“ ---
W=tool/android_widget
RES=android/app/src/main/res
cp -r $W/res/* $RES/
KT=$(dirname "$(find android/app/src/main -name 'MainActivity.kt' | head -1)")
cp $W/kotlin/*.kt "$KT/"
python3 - "$M" <<'PY'
import sys
p = sys.argv[1]
s = open(p, encoding="utf-8").read()
if "unterwegs-launcher-query" not in s:
    s = s.replace("</manifest>", """    <!-- unterwegs-launcher-query -->
    <queries>
        <intent>
            <action android:name="android.intent.action.MAIN"/>
            <category android:name="android.intent.category.LAUNCHER"/>
        </intent>
    </queries>
</manifest>""", 1)
if "TourWidgetProvider" not in s:
    rec = """
        <receiver android:name=".TourWidgetProvider" android:exported="true">
            <intent-filter>
                <action android:name="android.appwidget.action.APPWIDGET_UPDATE"/>
            </intent-filter>
            <meta-data android:name="android.appwidget.provider" android:resource="@xml/tour_widget_info"/>
        </receiver>
    </application>"""
    s = s.replace("</application>", rec, 1)
open(p, "w", encoding="utf-8").write(s)
PY
echo "Widget eingerichtet"

# --- Eingebautes Radio (just_audio_background) ---
python3 - "$M" <<'PY'
import sys
p = sys.argv[1]
s = open(p, encoding="utf-8").read()
RADIO = """
        <!-- unterwegs-radio: eingebautes Radio (just_audio_background) -->
        <service android:name="com.ryanheise.audioservice.AudioService"
            android:foregroundServiceType="mediaPlayback"
            android:exported="true" tools:ignore="Instantiatable">
            <intent-filter>
                <action android:name="android.media.browse.MediaBrowserService" />
            </intent-filter>
        </service>
        <receiver android:name="com.ryanheise.audioservice.MediaButtonReceiver"
            android:exported="true" tools:ignore="Instantiatable">
            <intent-filter>
                <action android:name="android.intent.action.MEDIA_BUTTON" />
            </intent-filter>
        </receiver>
    </application>"""
if "unterwegs-radio" not in s:
    if "xmlns:tools" not in s:
        s = s.replace('<manifest xmlns:android="http://schemas.android.com/apk/res/android"',
                      '<manifest xmlns:android="http://schemas.android.com/apk/res/android"\n    xmlns:tools="http://schemas.android.com/tools"', 1)
    s = s.replace('<uses-permission android:name="android.permission.FOREGROUND_SERVICE_LOCATION"/>',
                  '<uses-permission android:name="android.permission.FOREGROUND_SERVICE_LOCATION"/>\n    <uses-permission android:name="android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK"/>', 1)
    s = s.replace("</application>", RADIO, 1)
open(p, "w", encoding="utf-8").write(s)
PY
echo "Radio eingerichtet"

# --- Zusätzliche Abhängigkeiten (Health-Connect-Strecken) ---
G=android/app/build.gradle.kts
grep -q unterwegs-deps "$G" || cat >> "$G" <<'GR'
// unterwegs-deps: Health Connect (Samsung-Health-Strecken) + Coroutines
dependencies {
    implementation("androidx.health.connect:connect-client:1.1.0")
    implementation("androidx.lifecycle:lifecycle-runtime-ktx:2.8.7")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.8.1")
    implementation("androidx.core:core-ktx:1.13.1")
}
GR

# --- GPX über Teilen empfangen ---
python3 - "$M" <<'PY'
import sys
p = sys.argv[1]
s = open(p, encoding="utf-8").read()
F = """
            <!-- unterwegs-share: GPX über „Teilen → Unterwegs“ empfangen -->
            <intent-filter>
                <action android:name="android.intent.action.SEND"/>
                <action android:name="android.intent.action.SEND_MULTIPLE"/>
                <category android:name="android.intent.category.DEFAULT"/>
                <data android:mimeType="application/gpx+xml"/>
                <data android:mimeType="application/gpx"/>
                <data android:mimeType="application/xml"/>
                <data android:mimeType="text/xml"/>
                <data android:mimeType="application/octet-stream"/>
            </intent-filter>
            <intent-filter>
                <action android:name="android.intent.action.VIEW"/>
                <category android:name="android.intent.category.DEFAULT"/>
                <category android:name="android.intent.category.BROWSABLE"/>
                <data android:scheme="content"/>
                <data android:mimeType="application/gpx+xml"/>
                <data android:mimeType="application/gpx"/>
                <data android:mimeType="application/octet-stream"/>
            </intent-filter>
            <intent-filter>
                <action android:name="androidx.health.ACTION_SHOW_PERMISSIONS_RATIONALE"/>"""
if "unterwegs-share" not in s:
    s = s.replace('\n            <intent-filter>\n                <action android:name="androidx.health.ACTION_SHOW_PERMISSIONS_RATIONALE"/>', F, 1)
open(p, "w", encoding="utf-8").write(s)
PY

# --- Bluetooth-Headset ---
python3 - "$M" <<'PY'
import sys
p = sys.argv[1]
s = open(p, encoding="utf-8").read()
if "unterwegs-bt" not in s:
    s = s.replace('\n        <receiver android:name=".TourWidgetProvider"', """
        <!-- unterwegs-bt: Headset verbunden → Radio/Tour -->
        <receiver android:name=".BtReceiver" android:exported="true">
            <intent-filter>
                <action android:name="android.bluetooth.device.action.ACL_CONNECTED"/>
                <action android:name="android.bluetooth.device.action.ACL_DISCONNECTED"/>
            </intent-filter>
        </receiver>
        <receiver android:name=".TourWidgetProvider"""", 1)
    s = s.replace('<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>', """<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
    <uses-permission android:name="android.permission.BLUETOOTH_CONNECT"/>
    <uses-permission android:name="android.permission.BLUETOOTH" android:maxSdkVersion="30"/>""", 1)
open(p, "w", encoding="utf-8").write(s)
PY
