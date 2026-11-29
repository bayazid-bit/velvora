import 'dart:math';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'config.dart';
import 'store.dart';
import 'util.dart';

class CreateScreen extends StatefulWidget {
  const CreateScreen({super.key});
  @override State<CreateScreen> createState() => _CrS();
}

class _CrS extends State<CreateScreen> {
  final name = TextEditingController(), tag = TextEditingController(), persona = TextEditingController(),
      greet = TextEditingController(), age = TextEditingController(text: '24'), look = TextEditingController(text: 'long dark hair, green eyes, red dress');
  String gender = 'woman', style = 'realistic', emoji = '💋';
  int color = 0xFFE91E63, seed = Random().nextInt(99999);
  bool nsfw = false, pub = true, busy = false, preview = false, writing = false;
  final idea = TextEditingController();
  final tags = <String>{};
  static const emojis = ['💋', '🌙', '🔥', '🦊', '🐱', '😈', '👑', '🌸', '🎮', '🧠', '💫', '🍷'];
  static const colors = [0xFFE91E63, 0xFF9C27B0, 0xFF3F51B5, 0xFF009688, 0xFFFF5722, 0xFF795548];
  static const allTags = ['Flirty', 'Romantic', 'Shy', 'Dominant', 'Fantasy', 'Roleplay', 'Anime', 'Gamer', 'Mentor', 'Friendly'];
  static final bad = RegExp(
      r'\b(child|children|minor|underage|under-age|teen|teenager|schoolgirl|schoolboy|loli|lolita|shota|preteen|toddler|infant)\b|\b(1[0-7]|[1-9])\s*(yo|y/o|years?\s*old)',
      caseSensitive: false);

  String get imgUrl {
    final st = style == 'anime' ? 'anime illustration style' : 'photorealistic portrait';
    final p = 'portrait of an adult $gender over 21 years old, ${look.text}, $st, cinematic neon lighting, upper body, fully clothed, aesthetic, highly detailed';
    return 'https://image.pollinations.ai/prompt/${Uri.encodeComponent(p)}?width=512&height=768&nologo=true&seed=$seed';
  }

  Future<void> save() async {
    final a = int.tryParse(age.text) ?? 0;
    final all = '${name.text} ${tag.text} ${persona.text} ${greet.text} ${look.text}';
    if (name.text.trim().isEmpty || persona.text.trim().length < 20) { snack(context, 'Add a name and a persona (20+ characters).'); return; }
    if (a < 18) { snack(context, 'Characters must be adults (18+).'); return; }
    if (bad.hasMatch(all)) { snack(context, 'Characters must be adults. Please remove references to minors.'); return; }
    setState(() => busy = true);
    try {
      await fs.collection('characters').add({
        'name': name.text.trim(), 'tagline': tag.text.trim().isEmpty ? 'A new companion' : tag.text.trim(),
        'persona': persona.text.trim(), 'greeting': greet.text.trim().isEmpty ? 'Hi, I am ${name.text.trim()} 💫' : greet.text.trim(),
        'emoji': emoji, 'color': color, 'nsfw': nsfw, 'public': pub, 'age': a, 'tags': tags.toList(),
        'gender': gender == 'woman' ? 'Female' : gender == 'man' ? 'Male' : 'Non-binary',
        'img': preview ? imgUrl : '', 'owner': uid, 'ownerName': FirebaseAuth.instance.currentUser?.displayName ?? '',
        'createdAt': FieldValue.serverTimestamp(),
      });
      Log.e('create_char'); invalidatePublicChars();
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) snack(context, 'Could not save. Try again.');
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> aiWrite() async {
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

  InputDecoration d(String l) => InputDecoration(labelText: l, filled: true, fillColor: Colors.white10,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Create your companion')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Container(padding: const EdgeInsets.all(12), margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), gradient: const LinearGradient(colors: [Color(0x33FF2D75), Color(0x338E2DE2)])),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('✨ Write it for me', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                const SizedBox(height: 8),
                TextField(controller: idea, maxLength: 200, decoration: d('One sentence idea (e.g. a jealous ex who is now my boss)')),
                FilledButton(onPressed: writing ? null : aiWrite, child: Text(writing ? 'Writing…' : 'Generate with AI')),
              ])),
          const Text('Look', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: SegmentedButton<String>(segments: const [ButtonSegment(value: 'woman', label: Text('Woman')), ButtonSegment(value: 'man', label: Text('Man')), ButtonSegment(value: 'non-binary person', label: Text('NB'))],
                selected: {gender}, onSelectionChanged: (s) => setState(() => gender = s.first))),
          ]),
          const SizedBox(height: 8),
          SegmentedButton<String>(segments: const [ButtonSegment(value: 'realistic', label: Text('Realistic')), ButtonSegment(value: 'anime', label: Text('Anime'))],
              selected: {style}, onSelectionChanged: (s) => setState(() => style = s.first)),
          const SizedBox(height: 8),
          TextField(controller: look, decoration: d('Describe the look (hair, eyes, outfit…)')),
          const SizedBox(height: 8),
          Row(children: [
            FilledButton.icon(onPressed: () => setState(() { preview = true; seed = Random().nextInt(99999); }), icon: const Icon(Icons.auto_awesome), label: Text(preview ? 'Reroll portrait' : 'Generate portrait')),
            const SizedBox(width: 10),
            if (preview) TextButton(onPressed: () => setState(() => preview = false), child: const Text('Remove')),
          ]),
          if (preview) Padding(padding: const EdgeInsets.only(top: 10), child: ClipRRect(borderRadius: BorderRadius.circular(18),
              child: Image.network(imgUrl, height: 320, fit: BoxFit.cover,
                  loadingBuilder: (c, w, p) => p == null ? w : const SizedBox(height: 320, child: Center(child: Text('Painting your companion… (can take ~20s)'))),
                  errorBuilder: (_, __, ___) => const SizedBox(height: 120, child: Center(child: Text('Portrait service busy, try Reroll'))))))
          else Padding(padding: const EdgeInsets.only(top: 10), child: Wrap(spacing: 8, runSpacing: 8, children: [for (final e in emojis) ChoiceChip(label: Text(e, style: const TextStyle(fontSize: 22)), selected: emoji == e, onSelected: (_) => setState(() => emoji = e))])),
          const SizedBox(height: 12),
          Wrap(spacing: 10, children: [for (final c in colors) GestureDetector(onTap: () => setState(() => color = c),
              child: CircleAvatar(radius: 16, backgroundColor: Color(c), child: color == c ? const Icon(Icons.check, size: 16) : null))]),
          const SizedBox(height: 16),
          TextField(controller: name, decoration: d('Name')),
          const SizedBox(height: 12),
          TextField(controller: tag, decoration: d('Short tagline')),
          const SizedBox(height: 12),
          TextField(controller: age, keyboardType: TextInputType.number, decoration: d('Character age (18+)')),
          const SizedBox(height: 12),
          Wrap(spacing: 8, children: [for (final t in allTags) FilterChip(label: Text(t), selected: tags.contains(t), onSelected: (v) => setState(() => v ? tags.add(t) : tags.remove(t)))]),
          const SizedBox(height: 12),
          TextField(controller: persona, minLines: 4, maxLines: 8, decoration: d('Personality, backstory, scenario, how they talk')),
          const SizedBox(height: 12),
          TextField(controller: greet, minLines: 2, maxLines: 4, decoration: d('First message (use *actions* in asterisks)')),
          SwitchListTile(title: const Text('Spicy 🔥 (adult roleplay)'), value: nsfw, onChanged: (v) => setState(() => nsfw = v)),
          SwitchListTile(title: const Text('Share publicly in Discover'), value: pub, onChanged: (v) => setState(() => pub = v)),
          const SizedBox(height: 8),
          FilledButton(onPressed: busy ? null : save, child: Padding(padding: const EdgeInsets.all(14), child: Text(busy ? 'Saving…' : 'Create'))),
          const SizedBox(height: 30),
        ]),
      );
}
