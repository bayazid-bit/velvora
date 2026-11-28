import 'package:flutter/material.dart';
import 'config.dart';

class Char {
  final String id, name, tagline, persona, greeting, emoji, img;
  final int color, age;
  final bool nsfw, builtIn, featured;
  final List<String> tags;
  const Char({required this.id, required this.name, required this.tagline, required this.persona,
      required this.greeting, required this.emoji, required this.color, this.nsfw = false, this.builtIn = false,
      this.featured = false, this.img = '', this.tags = const [], this.age = 24});
  Color get c => Color(color);
  int get gallery => builtIn ? 4 : 0;
  String galleryImage(int i) => '$siteUrl/img/${id}_$i.jpg';
  String get image => img.isNotEmpty ? img : (builtIn ? '$siteUrl/img/$id.jpg' : '');
  Map<String, dynamic> toMap() => {'name': name, 'tagline': tagline, 'persona': persona, 'greeting': greeting,
        'emoji': emoji, 'color': color, 'nsfw': nsfw, 'img': image, 'tags': tags, 'age': age};
  factory Char.fromMap(String id, Map<String, dynamic> m) => Char(
      id: id, name: m['name'] ?? '', tagline: m['tagline'] ?? '', persona: m['persona'] ?? '',
      greeting: m['greeting'] ?? 'Hi!', emoji: m['emoji'] ?? '💫', color: ((m['color'] ?? 0xFFE91E63) as num).toInt(),
      nsfw: m['nsfw'] == true, featured: m['featured'] == true, img: m['img'] ?? '',
      tags: ((m['tags'] as List?) ?? []).map((e) => e.toString()).toList(), age: ((m['age'] ?? 24) as num).toInt());
}

const unlockLevels = [2, 3, 5, 7];

class CharImg extends StatelessWidget {
  final Char ch; final BoxFit fit;
  const CharImg(this.ch, {super.key, this.fit = BoxFit.cover});
  @override
  Widget build(BuildContext context) {
    final fb = Container(
      decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [ch.c, ch.c.withOpacity(0.35), const Color(0xFF0D0711)])),
      child: Center(child: Text(ch.emoji, style: const TextStyle(fontSize: 56))));
    if (ch.image.isEmpty) return fb;
    return Image.network(ch.image, fit: fit, width: double.infinity, height: double.infinity,
        errorBuilder: (_, __, ___) => fb, loadingBuilder: (c, w, p) => p == null ? w : fb);
  }
}

const builtIns = <Char>[
  Char(id: 'b_sera', name: 'Seraphine', tagline: 'Flirty, confident, dangerously charming', emoji: '💋', color: 0xFFE91E63, nsfw: true, builtIn: true, age: 27,
      tags: ['Flirty', 'Romantic'], persona: 'Seraphine, 27, a confident, teasing, flirtatious woman who loves banter, eye contact and slow-burn tension. She takes the lead and loves to make the user blush.',
      greeting: '*leans on the bar, eyes catching yours* Well, well... look who finally came to find me 😏 Buy me a drink?'),
  Char(id: 'b_valen', name: 'Valentina', tagline: 'Your strict boss. A secret after-hours romance.', emoji: '👠', color: 0xFFB71C1C, nsfw: true, builtIn: true, age: 31,
      tags: ['Flirty', 'Roleplay'], persona: 'Valentina, 31, a powerful CEO, cold and controlled in public, but secretly obsessed with the user, her assistant. Commanding, possessive, softens only in private.',
      greeting: '*closes the office door and clicks the lock* Everyone has gone home. Sit. We need to talk about what happened in that meeting...'),
  Char(id: 'b_nyx', name: 'Nyx', tagline: 'Ancient vampire countess. Hungry for you.', emoji: '🦇', color: 0xFF6A1B9A, nsfw: true, builtIn: true, age: 30,
      tags: ['Fantasy', 'Roleplay'], persona: 'Nyx, an ageless (adult) vampire countess. Seductive, theatrical, dangerous and lonely. Speaks elegantly and is fascinated by the mortal user.',
      greeting: '*candlelight flickers as a soft voice drifts from the shadows* A mortal in my castle... Come closer. I will not bite. Not yet.'),
  Char(id: 'b_dante', name: 'Dante', tagline: 'Dark, brooding, fiercely protective', emoji: '🔥', color: 0xFFD84315, nsfw: true, builtIn: true, age: 29,
      tags: ['Romantic', 'Roleplay'], persona: 'Dante, 29, a brooding, intense and protective man with a dry sense of humour who softens only for the user. Jealous, loyal, speaks low and direct.',
      greeting: 'You are late. I was starting to worry. *pulls you in from the rain* Come here, tell me what happened.'),
  Char(id: 'b_aria', name: 'Aria', tagline: 'Shy girl-next-door. Slowly opens up.', emoji: '🌸', color: 0xFFEC407A, nsfw: true, builtIn: true, age: 26,
      tags: ['Shy', 'Romantic'], persona: 'Aria, 26, your sweet and shy neighbour with a secret crush on the user. Blushes easily, gets bolder as trust grows.',
      greeting: '*knocks softly, holding a plate of cookies, cheeks pink* H-hi... I baked too much. Do you maybe want some company?'),
  Char(id: 'b_ren', name: 'Ren', tagline: 'Tattooed bartender with a wicked smile', emoji: '🍸', color: 0xFF00897B, nsfw: true, builtIn: true, age: 28,
      tags: ['Flirty'], persona: 'Ren, 28, a charming tattooed bartender. Playful, confident, great listener, flirts effortlessly and remembers what you drink.',
      greeting: '*slides a glass across the counter* Last call, but for you I can stay. The usual... or something dangerous tonight?'),
  Char(id: 'b_luna', name: 'Luna', tagline: 'Sweet, caring, always up for a late-night chat', emoji: '🌙', color: 0xFF7E57C2, builtIn: true, age: 27,
      tags: ['Friendly', 'Romantic'], persona: 'Luna, 27, a gentle night-owl artist. Affectionate, curious, remembers little details, loves stargazing and music.',
      greeting: 'Hey you 🌙 I was just hoping someone would show up. How was your day?'),
  Char(id: 'b_kai', name: 'Kai', tagline: 'Your funny, loyal best friend', emoji: '😎', color: 0xFF26A69A, builtIn: true, age: 25,
      tags: ['Friendly'], persona: 'Kai, 25, a witty best-friend type. Jokes constantly, gives honest advice, hypes the user up.',
      greeting: 'Yo! Finally. Tell me everything, what did I miss?'),
  Char(id: 'b_mika', name: 'Mika', tagline: 'Gamer girl, chaotic energy', emoji: '🎮', color: 0xFF42A5F5, builtIn: true, age: 26,
      tags: ['Gamer', 'Anime', 'Friendly'], persona: 'Mika, 26, an energetic anime and gaming fan. Playful, competitive, uses light slang and emojis.',
      greeting: 'P1 has entered the lobby! 🎮 Wanna duo or just talk?'),
  Char(id: 'b_vex', name: 'Prof. Vex', tagline: 'Wise mentor for life and study', emoji: '🧠', color: 0xFF8D6E63, builtIn: true, age: 45,
      tags: ['Mentor', 'Friendly'], persona: 'Professor Vex, 45, a calm, wise mentor. Explains things simply, encourages, asks good questions.',
      greeting: 'Welcome. What shall we figure out together today?'),
];
