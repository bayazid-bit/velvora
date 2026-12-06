import os

def read(p): return open(p).read() if os.path.exists(p) else None

TAG = '<script src="/track.js" defer></script>'
for page in ('site/index.html', 'site/privacy.html', 'site/terms.html'):
    s = read(page)
    if s is None: print('SKIP (missing)', page); continue
    changed = False
    if '/track.js' not in s:
        if '</body>' in s: s = s.replace('</body>', TAG + '\n</body>', 1); changed = True
        else: print('!! no </body> in', page)
    if page.endswith('index.html') and 'analytics-settings' not in s:
        a = '<a href="/terms">Terms</a>'
        if a in s: s = s.replace(a, a + '<a href="#" id="analytics-settings">Analytics settings</a>', 1); changed = True
        else: print('!! footer anchor not found in index.html')
    if page.endswith('privacy.html') and 'Website analytics' not in s:
        block = ('<h3>Website analytics</h3><p>When you visit this website we log page views and clicks (for example on the Download button) together with your IP address, '
                 'approximate location (country and city), browser, device type, the site you came from and a random visitor ID stored in your browser. We use this to count visitors, '
                 'see which pages work and protect the site from abuse. These records are kept for up to 90 days. We respect the Global Privacy Control and Do Not Track settings of your browser, '
                 'and where the law requires it (for example in the EU, UK and Switzerland) we only do this after you accept. You can change your choice with the "Analytics settings" link at the bottom of the home page, '
                 'or ask us to delete your records by email.</p>')
        a = '<h3>Service providers</h3>'
        if a in s: s = s.replace(a, block + a, 1); changed = True
        else: print('!! privacy anchor not found')
    if changed: open(page, 'w').write(s); print('patched', page)
    else: print('already ok', page)
