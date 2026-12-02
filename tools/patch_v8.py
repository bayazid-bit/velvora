import os, re

def read(p): return open(p).read() if os.path.exists(p) else None

# 1) CI: new Flutter packages for photo upload
s = read('tools/ci_prepare.sh')
if s is None: print('SKIP tools/ci_prepare.sh (missing)')
elif 'image_picker' in s: print('ci_prepare.sh already has image_picker')
elif 'flutter_tts' in s:
    open('tools/ci_prepare.sh', 'w').write(s.replace('flutter_tts', 'flutter_tts image_picker image', 1)); print('patched tools/ci_prepare.sh')
else: print('!! could not find the package list in tools/ci_prepare.sh')

# 2) Worker config: admin email (for image removal) – the KV binding is added by the command in the instructions
s = read('worker/wrangler.toml')
if s is None: print('SKIP worker/wrangler.toml')
elif 'ADMIN_EMAIL' in s: print('wrangler.toml already has ADMIN_EMAIL')
else:
    open('worker/wrangler.toml', 'w').write(s.replace('[vars]', '[vars]\nADMIN_EMAIL = "bayazid.mtu@gmail.com"', 1)); print('patched worker/wrangler.toml')

# 3) Admin panel: needs the worker URL (read from the app config)
cfg = read('app_src/lib/config.dart'); fb = read('site/fbconfig.js')
m = re.search(r"workerUrl\s*=\s*'([^']+)'", cfg or '')
if fb is None or not m: print('SKIP fbconfig.js (missing file or worker url)')
elif 'workerUrl' in fb: print('fbconfig.js already has workerUrl')
else:
    open('site/fbconfig.js', 'a').write("\nexport const workerUrl = '%s';\n" % m.group(1)); print('patched site/fbconfig.js')

# 4) Terms + privacy wording for uploaded photos
t = read('site/terms.html')
if t and 'Uploaded photos' not in t:
    t = t.replace('</ol>', '<li><b>Uploaded photos.</b> You may only upload pictures of adult (18+) fictional, illustrated or AI-generated characters, or of adults who gave you permission. No minors, no real people without their consent, nothing illegal. Photos used for public characters are reviewed and may be removed.</li></ol>', 1)
    open('site/terms.html', 'w').write(t); print('patched site/terms.html')
p = read('site/privacy.html')
if p and 'Photos you upload' not in p:
    a = '<li>Payment references you submit when buying coins.</li>'
    if a in p:
        open('site/privacy.html', 'w').write(p.replace(a, a + '<li>Photos you upload (profile picture or character portraits), stored with our service provider Cloudflare.</li>', 1)); print('patched site/privacy.html')
    else: print('!! privacy.html anchor not found')
