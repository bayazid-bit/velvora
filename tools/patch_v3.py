p='app_src/lib/main.dart'
s=open(p).read()
if "import 'daily.dart';" not in s:
    s=s.replace("import 'chat.dart';","import 'chat.dart';\nimport 'daily.dart';",1)
    key="              SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(16, 6, 16, 6), child: TextField("
    if key in s:
        s=s.replace(key,"              const SliverToBoxAdapter(child: DailyBanner()),\n"+key,1)
        print('main.dart patched')
    else:
        print('WARNING: search bar anchor not found; DailyBanner not inserted')
    open(p,'w').write(s)
else:
    print('already patched')
