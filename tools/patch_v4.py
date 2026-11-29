import json, os, re

def edit(path, pairs):
    if not os.path.exists(path):
        print('SKIP (missing)', path); return
    s = open(path).read(); ok = True
    for label, old, new in pairs:
        if new in s and old not in s: continue            # already applied
        if old not in s:
            print('  !! anchor not found:', path, '->', label); ok = False; continue
        s = s.replace(old, new, 1)
    open(path, 'w').write(s)
    print(('patched ' if ok else 'PARTIAL ') + path)

# ---------------- main.dart ----------------
edit('app_src/lib/main.dart', [
 ('import store', "import 'updater.dart';", "import 'store.dart';\nimport 'updater.dart';"),
 ('login: stop store', "    super.initState();\n    WidgetsBinding.instance.addPostFrameCallback((_) => checkUpdate(context));\n  }\n\n  Future<void> go() async {",
                      "    super.initState();\n    WidgetsBinding.instance.addPostFrameCallback((_) { UserStore.stop(); checkUpdate(context); });\n  }\n\n  Future<void> go() async {"),
 ('boot user', "          return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(\n            stream: fs.collection('users').doc(uid).snapshots(),\n            builder: (c, u) {\n              if (u.data?.data()?['banned'] == true) {",
               "          UserStore.start();\n          return ValueListenableBuilder<Map<String, dynamic>?>(\n            valueListenable: UserStore.data,\n            builder: (c, u, _) {\n              if (u?['banned'] == true) {"),
 ('boot config', "              return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(\n                stream: fs.collection('config').doc('app').snapshots(),\n                builder: (c, a) {\n                  if (a.data?.data()?['maintenance'] == true) {",
                 "              return FutureBuilder<Map<String, dynamic>>(\n                future: appCfg(),\n                builder: (c, a) {\n                  if (a.data?['maintenance'] == true) {"),
 ('discover future', "  Widget build(BuildContext context) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(\n        stream: fs.collection('characters').where('public', isEqualTo: true).limit(150).snapshots(),\n        builder: (c, s) => StreamBuilder",
                     "  Widget build(BuildContext context) => FutureBuilder<List<Char>>(\n        future: _f,\n        builder: (c, s) => StreamBuilder"),
 ('discover list', "...?s.data?.docs.map((d) => Char.fromMap(d.id, d.data()))];", "...?s.data];"),
 ('discover refresh', "            return CustomScrollView(slivers: [\n              SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 6)",
                      "            return RefreshIndicator(onRefresh: () async { _f = publicChars(force: true); await _f; if (mounted) setState(() {}); }, child: CustomScrollView(slivers: [\n              SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 6)"),
 ('discover refresh end', "            ]);\n          },\n        ),\n      );\n\n  void open(Char x) {", "            ]));\n          },\n        ),\n      );\n\n  void open(Char x) {"),
 ('discover fields', "  String tag = 'All', query = '';", "  String tag = 'All', query = '';\n  late Future<List<Char>> _f = publicChars();\n  late Future<Map<String, dynamic>> _c = appCfg();"),
 ('header coins', """                StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                  stream: fs.collection('users').doc(uid).snapshots(),
                  builder: (c, u) => Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(20)),
                      child: Text('🪙 ${u.data?.data()?['coins'] ?? '…'}', style: const TextStyle(fontWeight: FontWeight.w800)))),""",
 """                ValueListenableBuilder<Map<String, dynamic>?>(
                  valueListenable: UserStore.data,
                  builder: (c, u, _) => Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(20)),
                      child: Text('🪙 ${u?['coins'] ?? '…'}', style: const TextStyle(fontWeight: FontWeight.w800)))),"""),
 ('announce', """              SliverToBoxAdapter(child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream: fs.collection('config').doc('app').snapshots(),
                builder: (c, a) {
                  final t = (a.data?.data()?['announce'] ?? '').toString();""",
 """              SliverToBoxAdapter(child: FutureBuilder<Map<String, dynamic>>(
                future: _c,
                builder: (c, a) {
                  final t = (a.data?['announce'] ?? '').toString();"""),
])

# ---------------- charpage.dart: cached gallery images ----------------
edit('app_src/lib/charpage.dart', [
 ('import cached', "import 'characters.dart';", "import 'package:cached_network_image/cached_network_image.dart';\nimport 'characters.dart';"),
 ('gallery image', """                  final img = Image.network(url, fit: BoxFit.cover, width: 140, height: 210,
                      errorBuilder: (_, __, ___) => Container(width: 140, height: 210, color: const Color(0xFF241730), child: const Icon(Icons.image_not_supported, color: Colors.white24)));""",
 """                  final img = CachedNetworkImage(imageUrl: url, fit: BoxFit.cover, width: 140, height: 210,
                      placeholder: (_, __) => Container(width: 140, height: 210, color: const Color(0xFF241730)),
                      errorWidget: (_, __, ___) => Container(width: 140, height: 210, color: const Color(0xFF241730), child: const Icon(Icons.image_not_supported, color: Colors.white24)));"""),
])

# ---------------- create.dart: "Write it for me" ----------------
edit('app_src/lib/create.dart', [
 ('imports', "import 'util.dart';", "import 'dart:convert';\nimport 'package:http/http.dart' as http;\nimport 'package:shared_preferences/shared_preferences.dart';\nimport 'config.dart';\nimport 'store.dart';\nimport 'util.dart';"),
 ('fields', "  bool nsfw = false, pub = true, busy = false, preview = false;", "  bool nsfw = false, pub = true, busy = false, preview = false, writing = false;\n  final idea = TextEditingController();"),
 ('method', "  InputDecoration d(String l)", """  Future<void> aiWrite() async {
    final prefs = await SharedPreferences.getInstance();
    final day = DateTime.now().toIso8601String().substring(0, 10);
    final n = prefs.getString('aiw_day') == day ? (prefs.getInt('aiw_n') ?? 0) : 0;
    if (n >= 5) { snack(context, 'Daily limit reached (5). Try again tomorrow.'); return; }
    if (idea.text.trim().length < 8) { snack(context, 'Describe your idea in a sentence.'); return; }
    setState(() => writing = true);
    try {
      final tok = await FirebaseAuth.instance.currentUser!.getIdToken();
      final r = await http.post(Uri.parse('$workerUrl/gen'), headers: {'Authorization': 'Bearer $tok', 'Content-Type': 'application/json'},
          body: jsonEncode({'idea': idea.text.trim()})).timeout(const Duration(seconds: 60));
      if (r.statusCode != 200) throw Exception('server ${r.statusCode}');
      final j = jsonDecode(r.body) as Map<String, dynamic>;
      setState(() {
        name.text = (j['name'] ?? '').toString(); tag.text = (j['tagline'] ?? '').toString();
        persona.text = (j['persona'] ?? '').toString(); greet.text = (j['greeting'] ?? '').toString();
        tags..clear()..addAll(((j['tags'] as List?) ?? []).map((e) => e.toString()).where((t) => allTags.contains(t)));
      });
      await prefs.setString('aiw_day', day); await prefs.setInt('aiw_n', n + 1);
    } catch (e) { if (mounted) snack(context, 'Could not write it: $e'); }
    if (mounted) setState(() => writing = false);
  }

  InputDecoration d(String l)"""),
 ('ui', "          const Text('Look', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),", """          Container(padding: const EdgeInsets.all(12), margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), gradient: const LinearGradient(colors: [Color(0x33FF2D75), Color(0x338E2DE2)])),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('✨ Write it for me', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                const SizedBox(height: 8),
                TextField(controller: idea, maxLength: 200, decoration: d('One sentence idea (e.g. a jealous ex who is now my boss)')),
                FilledButton(onPressed: writing ? null : aiWrite, child: Text(writing ? 'Writing…' : 'Generate with AI')),
              ])),
          const Text('Look', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),"""),
 ('invalidate', "      Log.e('create_char');", "      Log.e('create_char'); invalidatePublicChars();"),
])

# ---------------- admin.html: read new chat log ----------------
p = 'site/admin.html'
if os.path.exists(p):
    s = open(p).read()
    i = s.find(" if(a==='msgs'){")
    if i > 0 and 'chatlog' not in s:
        j = s.find('\n', i)
        new = (" if(a==='msgs'){/*chatlog*/const cd=await getDoc(doc(db,'users',b.dataset.u,'chats',id));const lg=cd.exists()?(cd.data().log||[]):[];let h=lg.map(m=>`<div class=\"m ${m.r==='u'?'u':''}\">${esc(m.t)}</div>`).join('');"
               "if(!h){const s=await getDocs(query(collection(db,'users',b.dataset.u,'chats',id,'msgs'),orderBy('t','asc'),limit(300)));h=s.docs.map(d=>`<div class=\"m ${d.data().role==='user'?'u':''}\">${esc(d.data().text)}</div>`).join('')}$('#msgs').innerHTML=h}")
        s = s[:i] + new + s[j:]
        open(p, 'w').write(s); print('patched', p)
    else:
        print('admin: already patched or anchor missing')

# ---------------- firebase.json: long image caching ----------------
p = 'firebase.json'
if os.path.exists(p):
    j = json.load(open(p))
    h = j['hosting']
    h['headers'] = [{"source": "/img/**", "headers": [{"key": "Cache-Control", "value": "public, max-age=604800"}]}]
    json.dump(j, open(p, 'w'), indent=1); print('patched', p)

# ---------------- CI: new packages + TTS manifest query ----------------
p = 'tools/ci_prepare.sh'
if os.path.exists(p):
    s = open(p).read()
    if 'flutter_tts' not in s:
        s = s.replace('share_plus:^10.1.4', 'share_plus:^10.1.4 cached_network_image flutter_tts', 1)
        s += """
# text-to-speech needs this on Android 11+
python3 - <<'PY'
p='android/app/src/main/AndroidManifest.xml'
s=open(p).read()
if 'TTS_SERVICE' not in s:
    s=s.replace('<application','<queries><intent><action android:name="android.intent.action.TTS_SERVICE"/></intent></queries>\\n    <application',1)
open(p,'w').write(s)
PY
"""
        open(p, 'w').write(s); print('patched', p)
