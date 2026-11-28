#!/usr/bin/env bash
set -e
flutter create --org com.velvora --project-name velvora --platforms android .
rm -rf lib && cp -r app_src/lib lib
flutter pub add firebase_core firebase_auth cloud_firestore firebase_analytics http ota_update package_info_plus shared_preferences url_launcher share_plus:^10.1.4
sed -i 's/flutter\.minSdkVersion/23/' android/app/build.gradle*
python3 - <<'PY'
p='android/app/src/main/AndroidManifest.xml'
s=open(p).read()
perms='<uses-permission android:name="android.permission.INTERNET"/>\n    <uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES"/>\n    '
s=s.replace('<application',perms+'<application',1)
s=s.replace('android:label="velvora"','android:label="Velvora"')
open(p,'w').write(s)
PY
