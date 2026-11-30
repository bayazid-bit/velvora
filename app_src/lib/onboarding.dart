import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'characters.dart';
import 'charpage.dart';
import 'theme.dart';
import 'util.dart';

Future<void> maybeOnboard(BuildContext c) async {
  final p = await SharedPreferences.getInstance();
  if (p.getBool('onboarded') == true || !c.mounted) return;
  final res = await Navigator.push<Char?>(c, MaterialPageRoute(fullscreenDialog: true, builder: (_) => const OnboardingScreen()));
  if (res != null && c.mounted) Navigator.push(c, MaterialPageRoute(builder: (_) => CharPage(ch: res)));
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override State<OnboardingScreen> createState() => _OBS();
}

class _OBS extends State<OnboardingScreen> {
  final pc = PageController();
  int step = 0;
  late final TextEditingController name = TextEditingController(text: (FirebaseAuth.instance.currentUser?.displayName ?? '').split(' ').first);
  final moods = <String>{'Friendly chat'};
  String lang = 'English';
  static const moodList = [['Friendly chat', '😊'], ['Flirty & romantic', '😘'], ['Spicy 18+', '🔥'], ['Roleplay & fantasy', '🎭'], ['Advice & mentoring', '🧠']];
  static const langs = ['English', 'Banglish', 'বাংলা (Bangla)', 'हिन्दी (Hindi)', 'Español', 'Français', 'العربية (Arabic)', 'Português', 'Bahasa Indonesia'];

  Char recommend() {
    int score(Char x) {
      int s = 0;
      if (moods.contains('Spicy 18+') && x.nsfw) s += 3;
      if (!moods.contains('Spicy 18+') && x.nsfw) s -= 5;
      if (moods.contains('Friendly chat') && x.tags.contains('Friendly')) s += 2;
      if (moods.contains('Flirty & romantic') && (x.tags.contains('Flirty') || x.tags.contains('Romantic'))) s += 2;
      if (moods.contains('Roleplay & fantasy') && (x.tags.contains('Roleplay') || x.tags.contains('Fantasy'))) s += 2;
      if (moods.contains('Advice & mentoring') && x.tags.contains('Mentor')) s += 3;
      return s;
    }
    final l = [...builtIns]..sort((a, b) => score(b).compareTo(score(a)));
    return l.first;
  }

  Future<void> finish({bool skip = false}) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('onboarded', true);
    if (skip) { if (mounted) Navigator.pop(context); return; }
    await p.setString('lang', lang);
    await p.setBool('nsfw', moods.contains('Spicy 18+'));
    if (name.text.trim().isNotEmpty) { try { await fs.collection('users').doc(uid).update({'pname': name.text.trim()}); } catch (_) {} }
    Log.e('onboard');
    if (mounted) Navigator.pop(context, recommend());
  }

  void next() { if (step < 2) { setState(() => step++); pc.animateToPage(step, duration: const Duration(milliseconds: 300), curve: Curves.easeOut); } else { finish(); } }

  Widget title(String e, String t, String s) => Column(children: [
        Text(e, style: const TextStyle(fontSize: 56)), const SizedBox(height: 10),
        Text(t, textAlign: TextAlign.center, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
        const SizedBox(height: 8), Text(s, textAlign: TextAlign.center, style: const TextStyle(color: kLav)), const SizedBox(height: 24)]);

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Container(
          decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3B0A5E), kBg])),
          child: SafeArea(child: Padding(padding: const EdgeInsets.all(22), child: Column(children: [
            Row(children: [
              for (int i = 0; i < 3; i++) Expanded(child: Container(height: 4, margin: const EdgeInsets.only(right: 6), decoration: BoxDecoration(color: i <= step ? kPink : Colors.white12, borderRadius: BorderRadius.circular(4)))),
              TextButton(onPressed: () => finish(skip: true), child: const Text('Skip')),
            ]),
            Expanded(child: PageView(controller: pc, physics: const NeverScrollableScrollPhysics(), children: [
              Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                title('👋', 'What should we call you?', 'Your characters will use this name.'),
                TextField(controller: name, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20), decoration: InputDecoration(hintText: 'Your name', filled: true, fillColor: kCard,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none))),
              ]),
              SingleChildScrollView(child: Column(children: [
                const SizedBox(height: 30),
                title('✨', 'What are you in the mood for?', 'Pick as many as you like. We will find your first match.'),
                for (final m in moodList) GestureDetector(
                  onTap: () => setState(() => moods.contains(m[0]) ? moods.remove(m[0]) : moods.add(m[0])),
                  child: Container(margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: moods.contains(m[0]) ? const Color(0x33FF3FA4) : kCard, borderRadius: BorderRadius.circular(16), border: Border.all(color: moods.contains(m[0]) ? kPink : kBorder.withOpacity(0.4), width: 1.5)),
                    child: Row(children: [Text(m[1], style: const TextStyle(fontSize: 26)), const SizedBox(width: 14), Text(m[0], style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)), const Spacer(), if (moods.contains(m[0])) const Icon(Icons.check_circle, color: kPink)]))),
              ])),
              SingleChildScrollView(child: Column(children: [
                const SizedBox(height: 30),
                title('🌍', 'Which language do you chat in?', 'You can change this any time in Settings.'),
                Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [for (final l in langs) ChoiceChip(label: Text(l), selected: lang == l, selectedColor: kPink, onSelected: (_) => setState(() => lang = l))]),
              ])),
            ])),
            SizedBox(width: double.infinity, height: 54, child: DecoratedBox(decoration: BoxDecoration(gradient: kGrad, borderRadius: BorderRadius.circular(28)),
              child: TextButton(onPressed: next, child: Text(step < 2 ? 'Continue' : 'Meet my first match 💗', style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800))))),
          ]))),
        ),
      );
}
