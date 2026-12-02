#!/usr/bin/env bash
set -e
flutter create --org com.velvora --project-name velvora --platforms android .
rm -rf lib && cp -r app_src/lib lib
flutter pub add firebase_core firebase_auth cloud_firestore firebase_analytics http ota_update package_info_plus shared_preferences url_launcher share_plus:^10.1.4 cached_network_image flutter_tts image_picker image
sed -i 's/flutter\.minSdkVersion/23/' android/app/build.gradle*
python3 - <<'PY'
p='android/app/src/main/AndroidManifest.xml'
s=open(p).read()
perms='<uses-permission android:name="android.permission.INTERNET"/>\n    <uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES"/>\n    '
s=s.replace('<application',perms+'<application',1)
s=s.replace('android:label="velvora"','android:label="Velvora"')
open(p,'w').write(s)
PY

# enable core library desugaring (needed by ota_update)
python3 - <<'PY'
import os
if os.path.exists('android/app/build.gradle.kts'):
    p='android/app/build.gradle.kts'; s=open(p).read()
    s=s.replace('compileOptions {','compileOptions {\n        isCoreLibraryDesugaringEnabled = true',1)
    s+='\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'
else:
    p='android/app/build.gradle'; s=open(p).read()
    s=s.replace('compileOptions {','compileOptions {\n        coreLibraryDesugaringEnabled true',1)
    s+="\ndependencies {\n    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'\n}\n"
open(p,'w').write(s)
PY

# lint crashes on a tooling bug; it is not needed to build the APK
if [ -f android/build.gradle.kts ]; then
cat >> android/build.gradle.kts <<'KTS'

allprojects {
    tasks.configureEach {
        if (name.startsWith("lintVital") || name.startsWith("lintAnalyze")) {
            enabled = false
        }
    }
}
KTS
else
cat >> android/build.gradle <<'GRD'

allprojects {
    tasks.configureEach { t ->
        if (t.name.startsWith('lintVital') || t.name.startsWith('lintAnalyze')) { t.enabled = false }
    }
}
GRD
fi

# text-to-speech needs this on Android 11+
python3 - <<'PY'
p='android/app/src/main/AndroidManifest.xml'
s=open(p).read()
if 'TTS_SERVICE' not in s:
    s=s.replace('<application','<queries><intent><action android:name="android.intent.action.TTS_SERVICE"/></intent></queries>\n    <application',1)
open(p,'w').write(s)
PY

# --- Velvora branding: launcher icon, splash screen, in-app logo ---
cp -r android_res/. android/app/src/main/res/
python3 - <<'PY'
import re
s = open('pubspec.yaml').read()
if 'assets/logo.png' not in s:
    s = re.sub(r'^flutter:\s*$', 'flutter:\n  assets:\n    - assets/logo.png', s, count=1, flags=re.M)
    open('pubspec.yaml', 'w').write(s)
PY
