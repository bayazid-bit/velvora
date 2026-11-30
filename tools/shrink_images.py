# Shrinks site/img/*.jpg to 640px wide, quality 72 (about 60-80 KB each). Originals are backed up first.
import os, glob, shutil
from PIL import Image
src = 'site/img'; bak = os.path.expanduser('~/velvora_img_backup')
os.makedirs(bak, exist_ok=True)
tot_b = tot_a = 0
for f in sorted(glob.glob(src + '/*.png')):
    print(f) 
    if os.path.getsize(f) < 1000: print('skip empty', f); continue
    b = os.path.join(bak, os.path.basename(f))
    if not os.path.exists(b): shutil.copy2(f, b)
    before = os.path.getsize(f)
    try: im = Image.open(b).convert('RGB')
    except Exception as e: print('skip unreadable', f, e); continue          # always shrink from the original backup
    if im.width > 640: im = im.resize((640, int(im.height * 640 / im.width)), Image.LANCZOS)
    im.save(f.replace(".png",".jpg"), 'JPEG', quality=72, optimize=True, progressive=True)
    tot_b += os.path.getsize(b); tot_a += os.path.getsize(f)
print('before %.1f MB -> after %.1f MB (originals in %s)' % (tot_b / 1e6, tot_a / 1e6, bak))
