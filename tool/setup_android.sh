#!/usr/bin/env bash
# Generates the Android platform folder (if missing), applies the WhatsApp
# <queries> visibility block + app name, and builds launcher icons from the logo.
set -euo pipefail

if [ ! -d android ]; then
  flutter create --platforms=android --org com.rentmanager --project-name rent_manager .
  rm -f test/widget_test.dart
fi

python3 - <<'PY'
import re
path = "android/app/src/main/AndroidManifest.xml"
s = open(path, encoding="utf-8").read()

extra = """
        <intent>
            <action android:name="android.intent.action.VIEW" />
            <data android:scheme="https" />
        </intent>
        <package android:name="com.whatsapp" />
        <package android:name="com.whatsapp.w4b" />
"""
if 'com.whatsapp"' not in s:
    if "</queries>" in s:
        s = s.replace("</queries>", extra + "    </queries>", 1)
    else:
        s = s.replace("</manifest>", "    <queries>" + extra + "    </queries>\n</manifest>", 1)

s = re.sub(r'android:label="[^"]*"', 'android:label="Apartment Management"', s, count=1)
open(path, "w", encoding="utf-8").write(s)
print("AndroidManifest.xml patched")
PY

flutter pub get
dart run flutter_launcher_icons
