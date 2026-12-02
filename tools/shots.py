# Usage: python3 tools/shots.py ~/Pictures/shot1.png ~/Pictures/shot2.png ...   (up to 8 files, any names, png/jpg/webp)
# Shrinks them to website size, saves them in site/shots/ and writes list.json so the download page can show them.
import sys, os, glob, json
from PIL import Image
files = []
for a in sys.argv[1:]:
    files += sorted(glob.glob(os.path.expanduser(a))) or [os.path.expanduser(a)]
files = [f for f in files if os.path.isfile(f) and f.lower().endswith(('.png', '.jpg', '.jpeg', '.webp'))][:8]
if not files:
    sys.exit('No image files found. Example: python3 tools/shots.py ~/Pictures/*.png')
os.makedirs('site/shots', exist_ok=True)
for old in glob.glob('site/shots/*'): os.remove(old)
names = []
for i, f in enumerate(files, 1):
    im = Image.open(f).convert('RGB'); im.thumbnail((600, 1300))
    n = f'{i}.jpg'; im.save('site/shots/' + n, 'JPEG', quality=82, optimize=True); names.append(n)
    print('added', f, '->', n, im.size)
json.dump(names, open('site/shots/list.json', 'w'))
print('\nDone. Now run:  npx firebase-tools deploy --only hosting --project velvora-101ed')
