import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'firebase_options.dart';
import 'characters.dart';
import 'chat.dart';
import 'config.dart';
import 'create.dart';
import 'profile.dart';
import 'updater.dart';
import 'util.dart';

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
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFE91E63), brightness: Brightness.dark),
          scaffoldBackgroundColor: const Color(0xFF0D0711),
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

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override State<LoginScreen> createState() => _LS();
}

class _LS extends State<LoginScreen> {
  bool agree = false, busy = false;
  final code = TextEditingController();
  Future<void> go() async {
    setState(() => busy = true);
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString('refcode', code.text.trim());
      await FirebaseAuth.instance.signInWithProvider(GoogleAuthProvider());
    } catch (e) {
      if (mounted) snack(context, 'Sign-in failed. Please try again.');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Container(
          decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: [Color(0xFF3B0A2E), Color(0xFF0D0711), Color(0xFF1A0B3B)])),
          padding: const EdgeInsets.all(28),
          child: SafeArea(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Text('💋', style: TextStyle(fontSize: 64)),
              const SizedBox(height: 8),
              const Text(appName, style: TextStyle(fontSize: 44, fontWeight: FontWeight.w800, letterSpacing: 2)),
              const SizedBox(height: 6),
              const Text('Your private AI companions.\nFriends, flirts & fantasies.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 16)),
              const SizedBox(height: 36),
              TextField(controller: code, textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(labelText: 'Referral code (optional)', border: OutlineInputBorder())),
              CheckboxListTile(
                value: agree, onChanged: (v) => setState(() => agree = v ?? false), controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                title: const Text('I am 18 or older and accept the Terms & Privacy Policy. Characters are fictional AI.', style: TextStyle(fontSize: 13)),
              ),
              TextButton(onPressed: () => openUrl('$siteUrl/privacy'), child: const Text('Read Privacy Policy')),
              const SizedBox(height: 8),
              SizedBox(width: double.infinity, height: 52,
                child: FilledButton.icon(
                  onPressed: agree && !busy ? go : null,
                  icon: busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.login),
                  label: const Text('Continue with Google'),
                )),
            ]),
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
              const Text('Could not connect.'),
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
              return const Home();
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
            ? FloatingActionButton.extended(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CreateScreen())),
                icon: const Icon(Icons.auto_awesome), label: const Text('Create'))
            : null,
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (i) { setState(() => tab = i); Log.e('tab', {'i': i}); },
          destinations: const [
            NavigationDestination(icon: Icon(Icons.explore_outlined), selectedIcon: Icon(Icons.explore), label: 'Discover'),
            NavigationDestination(icon: Icon(Icons.chat_bubble_outline), selectedIcon: Icon(Icons.chat_bubble), label: 'Chats'),
            NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Me'),
          ],
        ),
      );
}

class Discover extends StatefulWidget {
  const Discover({super.key});
  @override State<Discover> createState() => _DS();
}

class _DS extends State<Discover> {
  String filter = 'All';
  @override
  Widget build(BuildContext context) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: fs.collection('characters').where('public', isEqualTo: true).limit(100).snapshots(),
        builder: (c, s) {
          final all = <Char>[...builtIns, ...?s.data?.docs.map((d) => Char.fromMap(d.id, d.data()))];
          final list = all.where((x) => filter == 'All' || (filter == 'Spicy 🔥' ? x.nsfw : !x.nsfw)).toList();
          return CustomScrollView(slivers: [
            SliverToBoxAdapter(child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Discover', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, children: [for (final f in ['All', 'Friendly', 'Spicy 🔥']) ChoiceChip(label: Text(f), selected: filter == f, onSelected: (_) => setState(() => filter = f))]),
              ]))),
            SliverPadding(padding: const EdgeInsets.all(12), sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 0.78),
              itemCount: list.length,
              itemBuilder: (c, i) {
                final x = list[i];
                return GestureDetector(
                  onTap: () { Log.e('open_char', {'id': x.id}); Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(ch: x))); },
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(22),
                        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [x.c, x.c.withOpacity(0.35)])),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        Text(x.emoji, style: const TextStyle(fontSize: 44)),
                        if (x.nsfw) const Text('🔥 18+', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      ]),
                      const Spacer(),
                      Text(x.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text(x.tagline, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Colors.white70)),
                    ]),
                  ),
                );
              },
            )),
            const SliverToBoxAdapter(child: SizedBox(height: 80)),
          ]);
        },
      );
}

class ChatsTab extends StatelessWidget {
  const ChatsTab({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: fs.collection('users').doc(uid).collection('chats').orderBy('updated', descending: true).snapshots(),
        builder: (c, s) {
          final docs = s.data?.docs ?? [];
          if (docs.isEmpty) return const Center(child: Text('No chats yet.\nPick someone in Discover 💕', textAlign: TextAlign.center));
          return ListView(children: [
            const Padding(padding: EdgeInsets.all(16), child: Text('Chats', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800))),
            for (final d in docs)
              ListTile(
                leading: CircleAvatar(backgroundColor: Color((d['color'] ?? 0xFFE91E63) as int), child: Text(d['emoji'] ?? '💫')),
                title: Text(d['name'] ?? ''),
                subtitle: Text(d['last'] ?? '', maxLines: 1, overflow: TextOverflow.ellipsis),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(ch: Char.fromMap(d.id, d.data())))),
              ),
          ]);
        },
      );
}
