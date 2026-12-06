#!/usr/bin/env bash
# Ergänzt das von `flutter create` erzeugte Android-Projekt um
# Berechtigungen, App-Namen und minSdk.
set -euo pipefail
M=android/app/src/main/AndroidManifest.xml

if ! grep -q ACCESS_FINE_LOCATION "$M"; then
  python3 - "$M" <<'PY'
import sys, re
p = sys.argv[1]
s = open(p, encoding="utf-8").read()
perms = """
    <uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE"/>
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE_LOCATION"/>
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
    <uses-permission android:name="android.permission.WAKE_LOCK"/>
"""
s = re.sub(r'(<manifest[^>]*>)', r'\1' + perms, s, count=1)
s = re.sub(r'android:label="[^"]*"', 'android:label="Unterwegs"', s, count=1)
open(p, "w", encoding="utf-8").write(s)
PY
fi

for G in android/app/build.gradle.kts android/app/build.gradle; do
  [ -f "$G" ] || continue
  sed -i -E 's/minSdk( =|) flutter\.minSdkVersion/minSdk\1 24/; s/minSdkVersion flutter\.minSdkVersion/minSdkVersion 24/' "$G"
done

echo "--- AndroidManifest ---"; cat "$M"
echo "--- minSdk ---"; grep -n -i "minsdk" android/app/build.gradle* || true
