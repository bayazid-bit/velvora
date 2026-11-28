import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'util.dart';

class CreateScreen extends StatefulWidget {
  const CreateScreen({super.key});
  @override State<CreateScreen> createState() => _CrS();
}

class _CrS extends State<CreateScreen> {
  final name = TextEditingController(), tag = TextEditingController(), persona = TextEditingController(),
      greet = TextEditingController(), age = TextEditingController(text: '21');
  String emoji = '💋'; int color = 0xFFE91E63; bool nsfw = false, pub = true, busy = false;
  static const emojis = ['💋', '🌙', '🔥', '🦊', '🐱', '😈', '👑', '🌸', '🎮', '🧠', '💫', '🍷'];
  static const colors = [0xFFE91E63, 0xFF9C27B0, 0xFF3F51B5, 0xFF009688, 0xFFFF5722, 0xFF795548];
  static final bad = RegExp(
      r'\b(child|children|minor|underage|under-age|teen|teenager|schoolgirl|schoolboy|loli|lolita|shota|preteen|toddler|infant)\b|\b(1[0-7]|[1-9])\s*(yo|y/o|years?\s*old)',
      caseSensitive: false);

  Future<void> save() async {
    final a = int.tryParse(age.text) ?? 0;
    final all = '${name.text} ${tag.text} ${persona.text} ${greet.text}';
    if (name.text.trim().isEmpty || persona.text.trim().length < 20) { snack(context, 'Add a name and a persona (20+ characters).'); return; }
    if (a < 18) { snack(context, 'Characters must be adults (18+).'); return; }
    if (bad.hasMatch(all)) { snack(context, 'Characters must be adults. Please remove references to minors.'); return; }
    setState(() => busy = true);
    try {
      await fs.collection('characters').add({
        'name': name.text.trim(), 'tagline': tag.text.trim().isEmpty ? 'A new companion' : tag.text.trim(),
        'persona': persona.text.trim(), 'greeting': greet.text.trim().isEmpty ? 'Hi, I am ${name.text.trim()} 💫' : greet.text.trim(),
        'emoji': emoji, 'color': color, 'nsfw': nsfw, 'public': pub, 'age': a,
        'owner': uid, 'ownerName': FirebaseAuth.instance.currentUser?.displayName ?? '', 'createdAt': FieldValue.serverTimestamp(),
      });
      Log.e('create_char');
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) snack(context, 'Could not save. Try again.');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Create companion')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Wrap(spacing: 8, runSpacing: 8, children: [for (final e in emojis) ChoiceChip(label: Text(e, style: const TextStyle(fontSize: 22)), selected: emoji == e, onSelected: (_) => setState(() => emoji = e))]),
          const SizedBox(height: 12),
          Wrap(spacing: 10, children: [for (final c in colors) GestureDetector(onTap: () => setState(() => color = c),
              child: CircleAvatar(radius: 16, backgroundColor: Color(c), child: color == c ? const Icon(Icons.check, size: 16) : null))]),
          const SizedBox(height: 12),
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Name', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          TextField(controller: tag, decoration: const InputDecoration(labelText: 'Short tagline', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          TextField(controller: age, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Character age (18+)', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          TextField(controller: persona, minLines: 4, maxLines: 8, decoration: const InputDecoration(labelText: 'Personality, backstory, how they talk', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          TextField(controller: greet, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'First message', border: OutlineInputBorder())),
          SwitchListTile(title: const Text('Spicy 🔥 (adult roleplay)'), value: nsfw, onChanged: (v) => setState(() => nsfw = v)),
          SwitchListTile(title: const Text('Share publicly in Discover'), value: pub, onChanged: (v) => setState(() => pub = v)),
          const SizedBox(height: 8),
          FilledButton(onPressed: busy ? null : save, child: Padding(padding: const EdgeInsets.all(14), child: Text(busy ? 'Saving…' : 'Create'))),
        ]),
      );
}
