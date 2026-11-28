import re
# characters.dart: add gallery helpers
p='app_src/lib/characters.dart'; s=open(p).read()
if 'galleryImage' not in s:
    s=s.replace("  Color get c => Color(color);","  Color get c => Color(color);\n  int get gallery => builtIn ? 4 : 0;\n  String galleryImage(int i) => '$siteUrl/img/${id}_$i.jpg';",1)
    s=s.replace("class CharImg extends","const unlockLevels = [2, 3, 5, 7];\n\nclass CharImg extends",1)
    open(p,'w').write(s); print('characters.dart patched')
# main.dart: drop old CharPage, import the new file
p='app_src/lib/main.dart'; s=open(p).read()
if "import 'charpage.dart';" not in s:
    s=s.replace("import 'chat.dart';","import 'chat.dart';\nimport 'charpage.dart';",1)
    a=s.find("class CharPage extends StatelessWidget {"); b=s.find("class ChatsTab extends StatelessWidget {")
    if a>0 and b>a: s=s[:a]+s[b:]
    open(p,'w').write(s); print('main.dart patched')
