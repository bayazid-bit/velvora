import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'firebase_options.dart';
import 'characters.dart';
import 'chat.dart';
import 'daily.dart';
import 'charpage.dart';
import 'config.dart';
import 'create.dart';
import 'profile.dart';
import 'updater.dart';
import 'util.dart';

const pink = Color(0xFFFF2D75);
const violet = Color(0xFF8E2DE2);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const VelvoraApp());
}

class VelvoraApp extends StatelessWidget {
  const VelvoraApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: appName,
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          colorScheme: ColorScheme.fromSeed(seedColor: pink, brightness: Brightness.dark, primary: pink),
          scaffoldBackgroundColor: const Color(0xFF0A050F),
          navigationBarTheme: const NavigationBarThemeData(backgroundColor: Color(0xFF120A1A), indicatorColor: Color(0x33FF2D75)),
        ),
        home: StreamBuilder<User?>(
          stream: FirebaseAuth.instance.authStateChanges(),
          builder: (c, s) {
            if (s.connectionState == ConnectionState.waiting) return const Scaffold(body: Center(child: CircularProgressIndicator()));
            return s.data == null ? const LoginScreen() : const Boot();
          },
        ),
      );
}

class Pulse extends StatefulWidget {
  final Widget child;
  const Pulse({super.key, required this.child});
  @override State<Pulse> createState() => _PulseS();
}

class _PulseS extends State<Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat(reverse: true);
  @override void dispose() { c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => AnimatedBuilder(animation: c, builder: (_, w) => Transform.scale(scale: 1 + c.value * 0.08, child: w), child: widget.child);
}

ShaderMask gradText(String t, double size) => ShaderMask(
    shaderCallback: (r) => const LinearGradient(colors: [pink, violet]).createShader(r),
    child: Text(t, style: TextStyle(fontSize: size, fontWeight: FontWeight.w900, letterSpacing: 1.5, color: Colors.white)));

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override State<LoginScreen> createState() => _LS();
}

class _LS extends State<LoginScreen> {
  bool agree = false, busy = false;
  final code = TextEditingController();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => checkUpdate(context));
  }

  Future<void> go() async {
    setState(() => busy = true);
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString('refcode', code.text.trim());
      await FirebaseAuth.instance.signInWithProvider(GoogleAuthProvider());
    } catch (e) {
      if (mounted) snack(context, 'Sign-in failed: $e');
    }
    if (mounted) setState(() => busy = false);
  }

  Widget feat(String e, String t) => Padding(padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [Text(e, style: const TextStyle(fontSize: 20)), const SizedBox(width: 12), Text(t, style: const TextStyle(color: Colors.white70))]));

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Container(
          decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
              colors: [Color(0xFF4A0A3A), Color(0xFF0A050F), Color(0xFF1B0B3F)])),
          padding: const EdgeInsets.all(26),
          child: SafeArea(
            child: SingleChildScrollView(
              child: Column(children: [
                const SizedBox(height: 30),
                const Pulse(child: Text('💋', style: TextStyle(fontSize: 70))),
                gradText(appName, 48),
                const SizedBox(height: 6),
                const Text('Your fantasy. Your rules.\nAI companions who never say no to a chat.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 15)),
                const SizedBox(height: 22),
                feat('💬', 'Unlimited roleplay with hot & friendly AI'),
                feat('🎭', 'Create your dream companion'),
                feat('🎁', 'Free daily coins & referral rewards'),
                const SizedBox(height: 22),
                TextField(controller: code, textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(labelText: 'Referral code (optional)', filled: true, fillColor: Colors.white10,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none))),
                CheckboxListTile(
                  value: agree, onChanged: (v) => setState(() => agree = v ?? false), controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero, activeColor: pink,
                  title: const Text('I am 18+ and accept the Terms & Privacy Policy. Characters are fictional AI.', style: TextStyle(fontSize: 12.5)),
                ),
                TextButton(onPressed: () => openUrl('$siteUrl/privacy'), child: const Text('Privacy Policy')),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity, height: 56,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(30),
                      gradient: LinearGradient(colors: agree ? [pink, violet] : [Colors.white12, Colors.white12])),
                  child: TextButton.icon(
                    onPressed: agree && !busy ? go : null,
                    icon: busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.login, color: Colors.white),
                    label: const Text('Continue with Google', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
                  )),
              ]),
            ),
          ),
        ),
      );
}

class Boot extends StatefulWidget {
  const Boot({super.key});
  @override State<Boot> createState() => _BootS();
}

class _BootS extends State<Boot> {
  late final Future<void> f = ensureUser();
  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
        future: f,
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) return const Scaffold(body: Center(child: CircularProgressIndicator()));
          if (s.hasError) {
            return Scaffold(body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('Could not connect: ${s.error}'),
              TextButton(onPressed: () => FirebaseAuth.instance.signOut(), child: const Text('Sign out & retry')),
            ])));
          }
          return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: fs.collection('users').doc(uid).snapshots(),
            builder: (c, u) {
              if (u.data?.data()?['banned'] == true) {
                return Scaffold(body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text('This account has been suspended.'),
                  TextButton(onPressed: () => FirebaseAuth.instance.signOut(), child: const Text('Sign out')),
                ])));
              }
              return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream: fs.collection('config').doc('app').snapshots(),
                builder: (c, a) {
                  if (a.data?.data()?['maintenance'] == true) {
                    return const Scaffold(body: Center(child: Padding(padding: EdgeInsets.all(30), child: Text('🛠 Velvora is getting even hotter.\nBe right back!', textAlign: TextAlign.center, style: TextStyle(fontSize: 18)))));
                  }
                  return const Home();
                });
            },
          );
        },
      );
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override State<Home> createState() => _HomeS();
}

class _HomeS extends State<Home> {
  int tab = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => checkUpdate(context));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(child: [const Discover(), const ChatsTab(), const Profile()][tab]),
        floatingActionButton: tab == 0
            ? Container(
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(30), gradient: const LinearGradient(colors: [pink, violet]),
                    boxShadow: const [BoxShadow(color: Color(0x66FF2D75), blurRadius: 18)]),
                child: FloatingActionButton.extended(
                  backgroundColor: Colors.transparent, elevation: 0,
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CreateScreen())),
                  icon: const Icon(Icons.auto_awesome, color: Colors.white), label: const Text('Create', style: TextStyle(color: Colors.white))))
            : null,
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (i) { setState(() => tab = i); Log.e('tab', {'i': i}); },
          destinations: const [
            NavigationDestination(icon: Icon(Icons.local_fire_department_outlined), selectedIcon: Icon(Icons.local_fire_department, color: pink), label: 'Discover'),
            NavigationDestination(icon: Icon(Icons.chat_bubble_outline), selectedIcon: Icon(Icons.chat_bubble, color: pink), label: 'Chats'),
            NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person, color: pink), label: 'Me'),
          ],
        ),
      );
}

class Discover extends StatefulWidget {
  const Discover({super.key});
  @override State<Discover> createState() => _DS();
}

class _DS extends State<Discover> {
  String tag = 'All', query = '';
  static const tags = ['All', '❤ Favorites', '🔥 Spicy', 'Friendly', 'Flirty', 'Romantic', 'Shy', 'Fantasy', 'Roleplay', 'Anime', 'Gamer', 'Mentor'];

  @override
  Widget build(BuildContext context) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: fs.collection('characters').where('public', isEqualTo: true).limit(150).snapshots(),
        builder: (c, s) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: fs.collection('users').doc(uid).collection('favs').snapshots(),
          builder: (c, f) {
            final favs = <String>{...?f.data?.docs.map((d) => d.id)};
            final all = <Char>[...builtIns, ...?s.data?.docs.map((d) => Char.fromMap(d.id, d.data()))];
            bool ok(Char x) {
              if (query.isNotEmpty && !'${x.name} ${x.tagline} ${x.tags.join(' ')}'.toLowerCase().contains(query)) return false;
              switch (tag) {
                case 'All': return true;
                case '❤ Favorites': return favs.contains(x.id);
                case '🔥 Spicy': return x.nsfw;
                case 'Friendly': return !x.nsfw || x.tags.contains('Friendly');
                default: return x.tags.contains(tag);
              }
            }
            final list = all.where(ok).toList();
            final feat = all.where((x) => x.featured || ['b_sera', 'b_valen', 'b_nyx', 'b_dante'].contains(x.id)).take(6).toList();
            return CustomScrollView(slivers: [
              SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 6), child: Row(children: [
                gradText(appName, 30), const Spacer(),
                StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                  stream: fs.collection('users').doc(uid).snapshots(),
                  builder: (c, u) => Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(20)),
                      child: Text('🪙 ${u.data?.data()?['coins'] ?? '…'}', style: const TextStyle(fontWeight: FontWeight.w800)))),
              ]))),
              SliverToBoxAdapter(child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream: fs.collection('config').doc('app').snapshots(),
                builder: (c, a) {
                  final t = (a.data?.data()?['announce'] ?? '').toString();
                  if (t.isEmpty) return const SizedBox();
                  return Container(margin: const EdgeInsets.fromLTRB(16, 4, 16, 4), padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), gradient: const LinearGradient(colors: [Color(0x55FF2D75), Color(0x558E2DE2)])),
                      child: Text('📣 $t'));
                })),
              const SliverToBoxAdapter(child: DailyBanner()),
              SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(16, 6, 16, 6), child: TextField(
                onChanged: (v) => setState(() => query = v.trim().toLowerCase()),
                decoration: InputDecoration(hintText: 'Search companions…', prefixIcon: const Icon(Icons.search), filled: true, fillColor: Colors.white10,
                    contentPadding: EdgeInsets.zero, border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none))))),
              SliverToBoxAdapter(child: SizedBox(height: 46, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
                for (final t in tags) Padding(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                    child: ChoiceChip(label: Text(t), selected: tag == t, selectedColor: pink, onSelected: (_) => setState(() => tag = t))),
              ]))),
              if (tag == 'All' && query.isEmpty && feat.isNotEmpty)
                SliverToBoxAdapter(child: SizedBox(height: 230, child: PageView(controller: PageController(viewportFraction: 0.86), children: [
                  for (final x in feat) GestureDetector(
                    onTap: () => open(x),
                    child: Container(margin: const EdgeInsets.fromLTRB(6, 8, 6, 8), decoration: BoxDecoration(borderRadius: BorderRadius.circular(24),
                        boxShadow: [BoxShadow(color: x.c.withOpacity(0.4), blurRadius: 16)]),
                      child: ClipRRect(borderRadius: BorderRadius.circular(24), child: Stack(fit: StackFit.expand, children: [
                        CharImg(x),
                        const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Color(0xDD000000)]))),
                        Positioned(left: 16, bottom: 14, right: 16, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: pink, borderRadius: BorderRadius.circular(10)), child: const Text('🔥 TRENDING', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800))),
                          const SizedBox(height: 6),
                          Text(x.name, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                          Text(x.tagline, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70)),
                        ])),
                      ]))))
                ]))),
              SliverPadding(padding: const EdgeInsets.fromLTRB(12, 4, 12, 90), sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 0.68),
                itemCount: list.length,
                itemBuilder: (c, i) => card(list[i], favs.contains(list[i].id), i),
              )),
            ]);
          },
        ),
      );

  void open(Char x) {
    Log.e('open_char', {'id': x.id});
    Navigator.push(context, MaterialPageRoute(builder: (_) => CharPage(ch: x)));
  }

  Widget card(Char x, bool fav, int i) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1), duration: Duration(milliseconds: 300 + (i % 8) * 70),
        builder: (c, v, child) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, (1 - v) * 24), child: child)),
        child: GestureDetector(
          onTap: () => open(x),
          child: ClipRRect(borderRadius: BorderRadius.circular(22), child: Stack(fit: StackFit.expand, children: [
            CharImg(x),
            const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.center, end: Alignment.bottomCenter, colors: [Colors.transparent, Color(0xEE000000)]))),
            Positioned(top: 8, left: 8, child: x.nsfw
                ? Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: pink, borderRadius: BorderRadius.circular(10)), child: const Text('🔥 18+', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)))
                : const SizedBox()),
            Positioned(top: 2, right: 2, child: IconButton(
              icon: Icon(fav ? Icons.favorite : Icons.favorite_border, color: fav ? pink : Colors.white70),
              onPressed: () => toggleFav(x.id, fav))),
            Positioned(left: 12, right: 12, bottom: 12, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(x.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
              const SizedBox(height: 2),
              Text(x.tagline, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Colors.white70)),
            ])),
          ])),
        ),
      );
}

Future<void> toggleFav(String id, bool fav) async {
  final r = fs.collection('users').doc(uid).collection('favs').doc(id);
  try { fav ? await r.delete() : await r.set({'t': FieldValue.serverTimestamp()}); } catch (_) {}
}

class ChatsTab extends StatelessWidget {
  const ChatsTab({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: fs.collection('users').doc(uid).collection('chats').orderBy('updated', descending: true).snapshots(),
        builder: (c, s) {
          final docs = s.data?.docs ?? [];
          if (docs.isEmpty) return const Center(child: Text('No chats yet.\nPick someone hot in Discover 💕', textAlign: TextAlign.center, style: TextStyle(fontSize: 16)));
          return ListView(children: [
            Padding(padding: const EdgeInsets.all(16), child: gradText('Chats', 28)),
            for (final d in docs)
              Builder(builder: (c) {
                final ch = Char.fromMap(d.id, d.data());
                final lvl = (((d.data()['xp'] ?? 0) as num).toInt()) ~/ 15 + 1;
                return ListTile(
                  leading: CircleAvatar(radius: 26, backgroundColor: ch.c, child: ClipOval(child: SizedBox(width: 52, height: 52, child: CharImg(ch)))),
                  title: Text(ch.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: Text(d.data()['last'] ?? '', maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: Text('💗 Lv $lvl', style: const TextStyle(color: pink, fontWeight: FontWeight.w700)),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(ch: ch))),
                );
              }),
          ]);
        },
      );
}
