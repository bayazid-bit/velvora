import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'firebase_options.dart';
import 'chats.dart';
import 'applock.dart';
import 'config.dart';
import 'create.dart';
import 'daily.dart';
import 'home.dart';
import 'onboarding.dart';
import 'profile.dart';
import 'quests.dart';
import 'store.dart';
import 'theme.dart';
import 'updater.dart';
import 'util.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ErrorWidget.builder = (d) => Container(color: kBg, alignment: Alignment.center, padding: const EdgeInsets.all(24),
      child: const Text('Something went wrong.\nPlease go back and try again.', textAlign: TextAlign.center, style: TextStyle(color: kLav, fontSize: 16, decoration: TextDecoration.none)));
  FlutterError.onError = (d) { FlutterError.presentError(d); try { FirebaseAnalytics.instance.logEvent(name: 'app_error'); } catch (_) {} };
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
          colorScheme: ColorScheme.fromSeed(seedColor: kPink, brightness: Brightness.dark, primary: kPink),
          scaffoldBackgroundColor: const Color(0xFF060521),
          navigationBarTheme: const NavigationBarThemeData(backgroundColor: Color(0xFF100E2E), indicatorColor: Color(0x33FF3FA4)),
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
    WidgetsBinding.instance.addPostFrameCallback((_) { UserStore.stop(); RecentStore.stop(); checkUpdate(context); });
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
              colors: [Color(0xFF4A0A3A), Color(0xFF060521), Color(0xFF1B0B3F)])),
          padding: const EdgeInsets.all(26),
          child: SafeArea(
            child: SingleChildScrollView(
              child: Column(children: [
                const SizedBox(height: 30),
                Pulse(child: ClipRRect(borderRadius: BorderRadius.circular(26), child: Image.asset('assets/logo.png', width: 112, height: 112, errorBuilder: (_, __, ___) => const Text('💋', style: TextStyle(fontSize: 70))))),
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
                  contentPadding: EdgeInsets.zero, activeColor: kPink,
                  title: const Text('I am 18+ and accept the Terms & Privacy Policy. Characters are fictional AI.', style: TextStyle(fontSize: 12.5)),
                ),
                TextButton(onPressed: () => openUrl('$siteUrl/privacy'), child: const Text('Privacy Policy')),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity, height: 56,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(30),
                      gradient: LinearGradient(colors: agree ? [kPink, kViolet] : [Colors.white12, Colors.white12])),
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
          UserStore.start();
          RecentStore.start();
          return ValueListenableBuilder<Map<String, dynamic>?>(
            valueListenable: UserStore.data,
            builder: (c, u, _) {
              if (u?['banned'] == true) {
                return Scaffold(body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text('This account has been suspended.'),
                  TextButton(onPressed: () => FirebaseAuth.instance.signOut(), child: const Text('Sign out')),
                ])));
              }
              return FutureBuilder<Map<String, dynamic>>(
                future: appCfg(),
                builder: (c, a) {
                  if (a.data?['maintenance'] == true) {
                    return const Scaffold(body: Center(child: Padding(padding: EdgeInsets.all(30), child: Text('🛠 Velvora is getting even hotter.\nBe right back!', textAlign: TextAlign.center, style: TextStyle(fontSize: 18)))));
                  }
                  return const AppLock(child: Home());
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
  final built = [true, false, false, false];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) { checkUpdate(context); maybeOnboard(context).then((_) { if (mounted) maybeWhatsNew(context); }); });
  }

  void go(int i) { setState(() { tab = i; built[i] = true; }); Log.e('tab', {'i': i}); }

  Widget item(int i, IconData off, IconData on, {bool dot = false}) => Expanded(child: InkWell(
        onTap: () => go(i),
        child: Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
          Icon(tab == i ? on : off, size: 30, color: tab == i ? kPink : kLav.withOpacity(0.75)),
          if (dot) Positioned(top: -2, right: 22, child: Container(width: 9, height: 9, decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle))),
        ]))));

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(bottom: false, child: IndexedStack(index: tab, children: [
          built[0] ? const HomeTab() : const SizedBox(),
          built[1] ? const ChatsTab() : const SizedBox(),
          built[2] ? const QuestsScreen() : const SizedBox(),
          built[3] ? const Profile() : const SizedBox(),
        ])),
        bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
          if (tab == 0) const QuestBar(),
          Container(
            decoration: const BoxDecoration(color: kNav, border: Border(top: BorderSide(color: Colors.white10))),
            child: SafeArea(top: false, child: ValueListenableBuilder<Map<String, dynamic>?>(
              valueListenable: UserStore.data,
              builder: (c, d, _) => Row(children: [
                item(0, Icons.home_outlined, Icons.home_rounded),
                item(1, Icons.chat_bubble_outline, Icons.chat_bubble),
                GestureDetector(
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CreateScreen())),
                  child: Container(width: 58, height: 58, margin: const EdgeInsets.only(bottom: 6), decoration: const BoxDecoration(shape: BoxShape.circle, gradient: kGrad, boxShadow: [BoxShadow(color: Color(0x88FF3FA4), blurRadius: 16)]),
                      child: const Icon(Icons.add, size: 32, color: Colors.white))),
                item(2, Icons.public, Icons.public, dot: dailyReady(d) || questReady(d)),
                item(3, Icons.person_outline, Icons.person),
              ]),
            )),
          ),
        ]),
      );
}
