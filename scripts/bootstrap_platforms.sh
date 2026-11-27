#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

if [[ ! -d android || ! -d ios ]]; then
  flutter create --platforms=android,ios --org com.sonora.app --project-name sonora "$TMP/sonora_native"
  [[ -d android ]] || cp -R "$TMP/sonora_native/android" "$ROOT/android"
  [[ -d ios ]] || cp -R "$TMP/sonora_native/ios" "$ROOT/ios"
fi

python3 - <<'PY'
from pathlib import Path
import re
root = Path('.')
manifest = root / 'android/app/src/main/AndroidManifest.xml'
if manifest.exists():
    text = manifest.read_text()
    permissions = '''    <uses-permission android:name="android.permission.FOREGROUND_SERVICE" />
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK" />
    <uses-permission android:name="android.permission.WAKE_LOCK" />
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS" />
'''
    if 'android.permission.FOREGROUND_SERVICE' not in text:
        text = text.replace('<application', permissions + '    <application', 1)
    service = '''        <service
            android:name="com.ryanheise.audioservice.AudioService"
            android:foregroundServiceType="mediaPlayback"
            android:exported="true">
            <intent-filter>
                <action android:name="android.media.browse.MediaBrowserService" />
            </intent-filter>
        </service>
        <receiver android:name="com.ryanheise.audioservice.MediaButtonReceiver" android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.MEDIA_BUTTON" />
            </intent-filter>
        </receiver>
'''
    if 'com.ryanheise.audioservice.AudioService' not in text:
        text = text.replace('</application>', service + '    </application>')
    manifest.write_text(text)

plist = root / 'ios/Runner/Info.plist'
if plist.exists():
    text = plist.read_text()
    if '<key>UIBackgroundModes</key>' not in text:
        text = text.replace('</dict>', '    <key>UIBackgroundModes</key>\n    <array>\n        <string>audio</string>\n    </array>\n</dict>')
    plist.write_text(text)
PY

echo "Native iOS/Android scaffolding is ready."
