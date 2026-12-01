# Adds the launcher icon, splash and in-app logo to the CI build.
p = 'tools/ci_prepare.sh'
s = open(p).read()
if 'android_res' in s:
    print('ci_prepare.sh already has the branding step')
else:
    s += '''
# --- Velvora branding: launcher icon, splash screen, in-app logo ---
cp -r android_res/. android/app/src/main/res/
python3 - <<'PY'
import re
s = open('pubspec.yaml').read()
if 'assets/logo.png' not in s:
    s = re.sub(r'^flutter:\\s*$', 'flutter:\\n  assets:\\n    - assets/logo.png', s, count=1, flags=re.M)
    open('pubspec.yaml', 'w').write(s)
PY
'''
    open(p, 'w').write(s); print('patched tools/ci_prepare.sh')
