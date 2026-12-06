#!/usr/bin/env bash
# Generates the Android platform folder (if missing), applies the WhatsApp
# <queries> visibility block + app name, bumps Kotlin, and builds launcher icons.
set -euo pipefail

if [ ! -d android ]; then
  flutter create --platforms=android --org com.rentmanager --project-name rent_manager .
  rm -f test/widget_test.dart
fi

python3 - <<'PY'
import re, os

# --- AndroidManifest: WhatsApp visibility + app name ---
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

# --- Kotlin Gradle plugin: bump to a version compatible with current libraries ---
KOTLIN = "1.9.24"
for f in ["android/settings.gradle", "android/settings.gradle.kts", "android/build.gradle", "android/build.gradle.kts"]:
    if not os.path.exists(f):
        continue
    t = open(f, encoding="utf-8").read()
    n = re.sub(r'(org\.jetbrains\.kotlin\.android"\s*(?:\)\s*)?version\s*\(?\s*")[^"]+(")', r'\g<1>' + KOTLIN + r'\g<2>', t)
    n = re.sub(r"(ext\.kotlin_version\s*=\s*')[^']+(')", r'\g<1>' + KOTLIN + r'\g<2>', n)
    n = re.sub(r'(ext\.kotlin_version\s*=\s*")[^"]+(")', r'\g<1>' + KOTLIN + r'\g<2>', n)
    if n != t:
        open(f, "w", encoding="utf-8").write(n)
        print("Kotlin bumped in", f)
PY

flutter pub get
dart run flutter_launcher_icons