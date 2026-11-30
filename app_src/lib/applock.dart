import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'theme.dart';
import 'util.dart';

String hashPin(String p) => p.codeUnits.fold<int>(17, (h, c) => (h * 31 + c) & 0x7fffffff).toString();

class AppLock extends StatefulWidget {
  final Widget child;
  const AppLock({super.key, required this.child});
  @override State<AppLock> createState() => _AL();
}

class _AL extends State<AppLock> with WidgetsBindingObserver {
  bool locked = false, loaded = false;
  String? pin;
  DateTime? bg;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load(true);
  }

  @override
  void dispose() { WidgetsBinding.instance.removeObserver(this); super.dispose(); }

  Future<void> load(bool first) async {
    final p = await SharedPreferences.getInstance();
    pin = p.getString('pin');
    if (mounted) setState(() { loaded = true; if (first && pin != null) locked = true; });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) async {
    if (s == AppLifecycleState.paused) { bg = DateTime.now(); }
    if (s == AppLifecycleState.resumed) {
      await load(false);
      if (pin != null && bg != null && DateTime.now().difference(bg!).inSeconds > 20 && mounted) setState(() => locked = true);
    }
  }

  @override
  Widget build(BuildContext context) => Stack(children: [
        widget.child,
        if (!loaded) Positioned.fill(child: Container(color: kBg)),
        if (locked && pin != null) Positioned.fill(child: _LockScreen(pin: pin!, onOk: () => setState(() => locked = false))),
      ]);
}

class _LockScreen extends StatefulWidget {
  final String pin; final VoidCallback onOk;
  const _LockScreen({required this.pin, required this.onOk});
  @override State<_LockScreen> createState() => _LSS();
}

class _LSS extends State<_LockScreen> {
  String entered = '';
  bool wrong = false;

  void tap(String d) {
    if (entered.length >= 4) return;
    setState(() { entered += d; wrong = false; });
    if (entered.length == 4) {
      if (hashPin(entered) == widget.pin) { widget.onOk(); }
      else { Future.delayed(const Duration(milliseconds: 250), () { if (mounted) setState(() { entered = ''; wrong = true; }); }); }
    }
  }

  @override
  Widget build(BuildContext context) => Material(
        color: kBg,
        child: SafeArea(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Text('🔒', style: TextStyle(fontSize: 48)), const SizedBox(height: 10),
          const Text('Enter your PIN', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 18),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (int i = 0; i < 4; i++) Container(margin: const EdgeInsets.all(8), width: 16, height: 16,
              decoration: BoxDecoration(shape: BoxShape.circle, color: i < entered.length ? kPink : Colors.white12))]),
          SizedBox(height: 22, child: wrong ? const Text('Wrong PIN', style: TextStyle(color: Colors.redAccent)) : null),
          const SizedBox(height: 10),
          for (final row in [['1', '2', '3'], ['4', '5', '6'], ['7', '8', '9'], ['', '0', '<']]) Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (final k in row) Padding(padding: const EdgeInsets.all(8), child: k.isEmpty ? const SizedBox(width: 72, height: 72) : InkWell(
              customBorder: const CircleBorder(),
              onTap: () => k == '<' ? setState(() { if (entered.isNotEmpty) entered = entered.substring(0, entered.length - 1); }) : tap(k),
              child: Container(width: 72, height: 72, alignment: Alignment.center, decoration: const BoxDecoration(shape: BoxShape.circle, color: kCard),
                  child: k == '<' ? const Icon(Icons.backspace_outlined) : Text(k, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700))))),
          ]),
          TextButton(onPressed: () async { final p = await SharedPreferences.getInstance(); await p.remove('pin'); await FirebaseAuth.instance.signOut(); },
              child: const Text('Forgot PIN? Sign out', style: TextStyle(color: kLav))),
        ])),
      );
}

Future<void> pinSettings(BuildContext c) async {
  final p = await SharedPreferences.getInstance();
  final has = p.getString('pin') != null;
  if (!c.mounted) return;
  final pin1 = TextEditingController(), pin2 = TextEditingController();
  final act = await showDialog<String>(context: c, builder: (_) => AlertDialog(
    title: Text(has ? 'App lock is ON' : 'Set an app lock PIN'),
    content: Column(mainAxisSize: MainAxisSize.min, children: [
      const Text('Asks for a 4-digit PIN when you open the app. Your chats stay private on shared phones.', style: TextStyle(fontSize: 13)),
      TextField(controller: pin1, obscureText: true, maxLength: 4, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: has ? 'New PIN' : 'PIN (4 digits)')),
      TextField(controller: pin2, obscureText: true, maxLength: 4, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Repeat PIN')),
    ]),
    actions: [
      if (has) TextButton(onPressed: () => Navigator.pop(c, 'remove'), child: const Text('Turn off')),
      TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
      FilledButton(onPressed: () => Navigator.pop(c, 'save'), child: const Text('Save')),
    ]));
  if (act == 'remove') { await p.remove('pin'); if (c.mounted) snack(c, 'App lock turned off'); }
  if (act == 'save') {
    if (pin1.text.length == 4 && pin1.text == pin2.text && RegExp(r'^\d{4}$').hasMatch(pin1.text)) { await p.setString('pin', hashPin(pin1.text)); if (c.mounted) snack(c, '🔒 App lock is on'); }
    else if (c.mounted) { snack(c, 'PINs must match and be 4 digits'); }
  }
}
