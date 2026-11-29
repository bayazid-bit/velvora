import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'characters.dart';
import 'config.dart';
import 'profile.dart';
import 'store.dart';
import 'util.dart';

class Msg {
  String role, text; bool fresh, local;
  Msg(this.role, this.text, {this.fresh = false, this.local = false});
}

class ChatScreen extends StatefulWidget {
  final Char ch;
  const ChatScreen({super.key, required this.ch});
  @override State<ChatScreen> createState() => _CS();
}

class _CS extends State<ChatScreen> {
  final msgs = <Msg>[];
  final ctl = TextEditingController();
  final sc = ScrollController();
  bool busy = false, loading = true, burst = false;
  int coins = 0, xp = 0, heat = 2, away = 0;
  String pname = '', pdesc = '', pins = '', scene = '', lang = 'English';
  List<String> sugg = [];
  FlutterTts? tts;
  Char get ch => widget.ch;
  int get level => xp ~/ 15 + 1;
  DocumentReference<Map<String, dynamic>> get chat => fs.collection('users').doc(uid).collection('chats').doc(ch.id);
  DocumentReference<Map<String, dynamic>> get userRef => fs.collection('users').doc(uid);
  static const heatIcons = ['', '🌶 Mild', '🔥 Hot', '🌋 Wild'];
  static const gifts = [['🌹', 'a red rose'], ['🍾', 'a bottle of champagne'], ['🍫', 'a box of chocolates'], ['🧸', 'a giant teddy bear'], ['💎', 'a diamond necklace'], ['💍', 'a ring']];
  static const scenes = ['Cozy night at home', 'Luxury hotel suite', 'Beach at sunset', 'Office after hours', 'Rooftop party', 'Bar at closing time', 'Rainy night, stuck indoors', 'Road trip'];
  List<String> get defaults => ch.nsfw
      ? ['😘 Come closer', 'Tell me what you want', 'Take the lead']
      : ['Tell me about you', 'Surprise me', 'What are you up to?'];

  void _onUser() {
    final d = UserStore.data.value;
    if (d != null && mounted) {
      setState(() { coins = ((d['coins'] ?? 0) as num).toInt(); pname = (d['pname'] ?? '').toString(); pdesc = (d['pdesc'] ?? '').toString(); });
    }
  }

  @override
  void initState() {
    super.initState();
    UserStore.data.addListener(_onUser);
    _onUser();
    load();
  }

  @override
  void dispose() { UserStore.data.removeListener(_onUser); tts?.stop(); ctl.dispose(); sc.dispose(); super.dispose(); }

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      lang = p.getString('lang') ?? 'English';
      final meta = await chat.get();
      final m = meta.data();
      if (m != null) {
        xp = ((m['xp'] ?? 0) as num).toInt();
        heat = ((m['heat'] ?? 2) as num).toInt().clamp(1, 3).toInt();
        pins = (m['pins'] ?? '').toString();
        scene = (m['scene'] ?? '').toString();
        final upd = (m['updated'] as Timestamp?)?.toDate();
        if (upd != null) away = DateTime.now().difference(upd).inHours;
        final log = m['log'] as List?;
        if (log != null) {
          for (final e in log) {
            final mm = Map<String, dynamic>.from(e as Map);
            msgs.add(Msg(mm['r'] == 'u' ? 'user' : 'assistant', mm['t'].toString()));
          }
        } else {
          final q = await chat.collection('msgs').orderBy('t', descending: true).limit(40).get(); // old chats (one-time)
          msgs.addAll(q.docs.reversed.map((d) => Msg(d['role'].toString(), d['text'].toString())));
        }
      }
    } catch (_) {}
    msgs.insert(0, Msg('assistant', ch.greeting, local: true));
    if (mounted) setState(() => loading = false);
    toEnd();
  }

  List<Map<String, String>> logOf(List<Msg> l) {
    final x = l.where((m) => !m.local).toList();
    final t = x.length > 60 ? x.sublist(x.length - 60) : x;
    return t.map((m) => {'r': m.role == 'user' ? 'u' : 'a', 't': m.text}).toList();
  }

  void toEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (sc.hasClients) sc.animateTo(sc.position.maxScrollExtent + 300, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      });

  void outOfCoins() => showDialog(context: context, builder: (_) => AlertDialog(
        title: const Text('Out of coins 🪙'),
        content: const Text('Claim your daily bonus, invite friends, or get more coins to keep the fire going.'),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
          FilledButton(onPressed: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const StoreScreen())); }, child: const Text('Get coins'))],
      ));

  String friendly(Object e) {
    final s = e.toString();
    if (s.contains('503')) return 'Servers are busy right now. Try again in a minute. No coin used.';
    if (s.contains('429')) return 'Slow down a little 😉 No coin used.';
    if (s.contains('TimeoutException')) return 'That took too long. Try again. No coin used.';
    return 'Failed: $e';
  }

  Future<Map<String, dynamic>> ai(List<Msg> hist) async {
    final tok = await FirebaseAuth.instance.currentUser!.getIdToken();
    final h = hist.length > 20 ? hist.sublist(hist.length - 20) : hist;
    final r = await http.post(Uri.parse('$workerUrl/chat'),
        headers: {'Authorization': 'Bearer $tok', 'Content-Type': 'application/json'},
        body: jsonEncode({'name': ch.name, 'persona': ch.persona, 'nsfw': ch.nsfw, 'level': level, 'heat': heat, 'pname': pname, 'pdesc': pdesc,
          'lang': lang, 'away': away, 'pins': pins, 'scene': scene,
          'messages': h.map((m) => {'role': m.role, 'text': m.text}).toList()})).timeout(const Duration(seconds: 70));
    if (r.statusCode != 200) throw Exception('server ${r.statusCode}');
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    return {'reply': (j['reply'] as String).trim(), 'sugg': ((j['suggestions'] as List?) ?? []).map((e) => e.toString()).toList()};
  }

  Future<void> send([String? q, int cost = 1, int bonusXp = 0]) async {
    final text = (q ?? ctl.text).trim();
    if (text.isEmpty || busy) return;
    if (coins < cost) { outOfCoins(); return; }
    setState(() { msgs.add(Msg('user', text)); busy = true; if (q == null) ctl.clear(); });
    toEnd();
    try {
      final res = await ai(msgs);
      final reply = res['reply'] as String;
      final add = 1 + bonusXp;
      final b = fs.batch();   // 2 writes per message: chat doc (history inside) + user doc (coins)
      b.set(chat, {...ch.toMap(), 'log': logOf([...msgs, Msg('assistant', reply)]), 'last': reply, 'heat': heat, 'scene': scene,
        'updated': FieldValue.serverTimestamp(), 'xp': FieldValue.increment(add)}, SetOptions(merge: true));
      b.update(userRef, {'coins': FieldValue.increment(-cost), 'msgCount': FieldValue.increment(1), 'lastSeen': FieldValue.serverTimestamp()});
      await b.commit();
      if (!mounted) return;
      final up = (xp + add) ~/ 15 > xp ~/ 15;
      setState(() {
        for (final m in msgs) { m.fresh = false; }
        msgs.add(Msg('assistant', reply, fresh: true)); xp += add; away = 0; if (up) burst = true;
        final sg = res['sugg'] as List<String>; sugg = sg.isNotEmpty ? sg : defaults;
      });
      if (up) {
        HapticFeedback.mediumImpact();
        Future.delayed(const Duration(milliseconds: 2200), () { if (mounted) setState(() => burst = false); });
      }
    } catch (e) {
      if (mounted) {
        setState(() { msgs.removeLast(); if (q == null) ctl.text = text; });
        snack(context, friendly(e));
      }
    }
    if (mounted) setState(() => busy = false);
    toEnd();
  }

  Future<void> regen() async {
    if (busy || msgs.length < 2 || msgs.last.role != 'assistant' || msgs.last.local) return;
    if (coins < 1) { outOfCoins(); return; }
    setState(() => busy = true);
    try {
      final res = await ai(msgs.sublist(0, msgs.length - 1));
      final reply = res['reply'] as String;
      final tmp = [...msgs]; tmp.last = Msg('assistant', reply);
      final b = fs.batch();
      b.set(chat, {'log': logOf(tmp), 'last': reply, 'updated': FieldValue.serverTimestamp()}, SetOptions(merge: true));
      b.update(userRef, {'coins': FieldValue.increment(-1), 'lastSeen': FieldValue.serverTimestamp()});
      await b.commit();
      if (mounted) setState(() { msgs.last.text = reply; msgs.last.fresh = true; final sg = res['sugg'] as List<String>; sugg = sg.isNotEmpty ? sg : defaults; });
    } catch (e) {
      if (mounted) snack(context, friendly(e));
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> reset() async {
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: const Text('Start over?'),
      content: const Text('This deletes the chat history and resets your love level with this character.'),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete'))]));
    if (ok != true) return;
    try {
      await chat.delete();
      if (mounted) setState(() { msgs.clear(); msgs.add(Msg('assistant', ch.greeting, local: true)); xp = 0; sugg = []; pins = ''; scene = ''; });
    } catch (e) { if (mounted) snack(context, 'Failed: $e'); }
  }

  Future<void> editPins() async {
    final c = TextEditingController(text: pins);
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: const Text('🧠 Memory'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('Facts ${widget.ch.name} should always remember (your job, likes, story so far).', style: const TextStyle(fontSize: 12)),
        TextField(controller: c, maxLength: 400, maxLines: 5, decoration: const InputDecoration(hintText: 'e.g. I work night shifts. I love red wine.')),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save'))]));
    if (ok != true) return;
    setState(() => pins = c.text.trim());
    try { await chat.set({'pins': pins}, SetOptions(merge: true)); } catch (_) {}
  }

  void pickScene() => showModalBottomSheet(context: context, backgroundColor: const Color(0xFF1C1126), builder: (_) => SafeArea(child: ListView(shrinkWrap: true, children: [
        const Padding(padding: EdgeInsets.all(16), child: Text('🎬 Set the scene', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
        for (final s in scenes) ListTile(title: Text(s), trailing: scene == s ? const Icon(Icons.check, color: Color(0xFFFF2D75)) : null,
            onTap: () { Navigator.pop(context); setState(() => scene = s); snack(context, 'Scene: $s'); }),
        if (scene.isNotEmpty) ListTile(title: const Text('Clear scene'), onTap: () { Navigator.pop(context); setState(() => scene = ''); }),
      ])));

  void giftSheet() => showModalBottomSheet(context: context, backgroundColor: const Color(0xFF1C1126), builder: (_) => SafeArea(child: Padding(
        padding: const EdgeInsets.all(16), child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('🎁 Send a gift', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const Text('3 🪙 each • +5 love XP', style: TextStyle(color: Colors.white54)),
          const SizedBox(height: 12),
          Wrap(spacing: 12, runSpacing: 12, children: [for (final g in gifts) GestureDetector(
            onTap: () { Navigator.pop(context); Log.e('gift'); send('*gives ${ch.name} ${g[1]}* ${g[0]}', 3, 5); },
            child: Container(width: 90, padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: const Color(0xFF2A1638), borderRadius: BorderRadius.circular(16)),
              child: Column(children: [Text(g[0], style: const TextStyle(fontSize: 34)), const SizedBox(height: 4), const Text('3 🪙', style: TextStyle(fontSize: 12))])))]),
        ]))));

  Future<void> speak(String t) async {
    try {
      tts ??= FlutterTts();
      await tts!.setPitch(0.9 + (ch.id.hashCode.abs() % 6) / 10);
      await tts!.setSpeechRate(0.45);
      final clean = t.replaceAll(RegExp(r'\*[^*]*\*'), '').trim();
      await tts!.speak(clean.isEmpty ? t : clean);
    } catch (_) {}
  }

  Widget bubble(Msg m, int i) {
    final me = m.role == 'user';
    final isLast = i == msgs.length - 1;
    return TweenAnimationBuilder<double>(
      key: ValueKey('$i-${m.role}'), tween: Tween(begin: 0, end: 1), duration: const Duration(milliseconds: 320),
      builder: (c, v, child) => Opacity(opacity: v, child: Transform.translate(offset: Offset(me ? (1 - v) * 20 : -(1 - v) * 20, 0), child: child)),
      child: Align(
        alignment: me ? Alignment.centerRight : Alignment.centerLeft,
        child: Column(crossAxisAlignment: me ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
          Container(
            margin: const EdgeInsets.symmetric(vertical: 4), padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
            decoration: BoxDecoration(
              color: me ? null : const Color(0xFF241730),
              gradient: me ? const LinearGradient(colors: [Color(0xFFFF2D75), Color(0xFF8E2DE2)]) : null,
              borderRadius: BorderRadius.only(topLeft: const Radius.circular(20), topRight: const Radius.circular(20),
                  bottomLeft: Radius.circular(me ? 20 : 4), bottomRight: Radius.circular(me ? 4 : 20))),
            child: (!me && m.fresh && isLast)
                ? TypeText(m.text, onTick: () { if (sc.hasClients) sc.jumpTo(sc.position.maxScrollExtent); })
                : SelectableText(m.text, style: const TextStyle(height: 1.35)),
          ),
          if (!me && !busy) Row(mainAxisSize: MainAxisSize.min, children: [
            InkWell(onTap: () => speak(m.text), child: const Padding(padding: EdgeInsets.fromLTRB(6, 0, 10, 6), child: Text('🔊', style: TextStyle(fontSize: 14)))),
            if (isLast && !m.local) InkWell(onTap: regen, child: const Padding(padding: EdgeInsets.fromLTRB(2, 0, 6, 6), child: Text('🔄 Regenerate (1 🪙)', style: TextStyle(fontSize: 12, color: Colors.white54)))),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          backgroundColor: const Color(0xFF120A1A),
          titleSpacing: 0,
          title: Row(children: [
            CircleAvatar(radius: 18, backgroundColor: ch.c, child: ClipOval(child: SizedBox(width: 36, height: 36, child: CharImg(ch)))),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(ch.name, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              Text(ch.nsfw ? '💗 Lv $level ${loveTitle(level)}  ·  ${heatIcons[heat]}' : '💗 Lv $level ${loveTitle(level)}', style: const TextStyle(fontSize: 11, color: Color(0xFFFF2D75))),
            ])),
          ]),
          actions: [
            Center(child: Text('🪙 $coins', style: const TextStyle(fontWeight: FontWeight.bold))),
            PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'reset') reset();
                if (v == 'scene') pickScene();
                if (v == 'pins') editPins();
                if (v.startsWith('heat')) { setState(() => heat = int.parse(v.substring(4))); snack(context, 'Heat: ${heatIcons[heat]}'); }
                if (v == 'report') { Log.e('report', {'char': ch.id}); snack(context, 'Thanks, we will review this character.'); }
              },
              itemBuilder: (_) => [
                if (ch.nsfw) ...[for (int i = 1; i <= 3; i++) PopupMenuItem(value: 'heat$i', child: Text('${heat == i ? '✓ ' : ''}Heat: ${heatIcons[i]}'))],
                const PopupMenuItem(value: 'scene', child: Text('🎬 Set the scene')),
                const PopupMenuItem(value: 'pins', child: Text('🧠 Memory')),
                const PopupMenuItem(value: 'reset', child: Text('Start over')),
                const PopupMenuItem(value: 'report', child: Text('Report character')),
              ]),
          ],
          bottom: PreferredSize(preferredSize: const Size.fromHeight(4), child: LinearProgressIndicator(value: (xp % 15) / 15, minHeight: 4, color: const Color(0xFFFF2D75), backgroundColor: Colors.white10)),
        ),
        body: Stack(children: [
          Positioned.fill(child: Opacity(opacity: 0.10, child: CharImg(ch))),
          Column(children: [
            Expanded(child: loading ? const Center(child: CircularProgressIndicator()) : ListView.builder(
              controller: sc, padding: const EdgeInsets.all(12), itemCount: msgs.length + (busy ? 1 : 0),
              itemBuilder: (c, i) => i == msgs.length
                  ? const Align(alignment: Alignment.centerLeft, child: Padding(padding: EdgeInsets.all(10), child: Dots()))
                  : bubble(msgs[i], i),
            )),
            if (!busy && !loading) SizedBox(height: 44, child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: ListView(key: ValueKey(sugg.join('|')), scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 10), children: [
                for (final q in (sugg.isEmpty ? defaults : sugg)) Padding(padding: const EdgeInsets.only(right: 8, top: 4, bottom: 4),
                    child: ActionChip(backgroundColor: const Color(0xFF2A1638), side: const BorderSide(color: Color(0x66FF2D75)),
                        label: Text(q, style: const TextStyle(fontSize: 13)), onPressed: () { HapticFeedback.selectionClick(); send(q); })),
              ]))),
            SafeArea(child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 6, 10, 8),
              child: Row(children: [
                IconButton(onPressed: busy ? null : giftSheet, icon: const Text('🎁', style: TextStyle(fontSize: 22))),
                Expanded(child: TextField(controller: ctl, minLines: 1, maxLines: 4, textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(hintText: 'Message ${ch.name}…', filled: true, fillColor: const Color(0xFF1C1126),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(26), borderSide: BorderSide.none)))),
                const SizedBox(width: 8),
                Container(decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [Color(0xFFFF2D75), Color(0xFF8E2DE2)])),
                    child: IconButton(onPressed: busy ? null : () => send(), icon: const Icon(Icons.send, color: Colors.white))),
              ]),
            )),
          ]),
          if (burst) Positioned.fill(child: IgnorePointer(child: Stack(children: [
            Center(child: Text('💗 ${loveTitle(level)}!', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, shadows: [Shadow(blurRadius: 16, color: Color(0xFFFF2D75))]))),
            for (int i = 0; i < 14; i++) TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1), duration: Duration(milliseconds: 1400 + i * 60),
              builder: (c, v, _) => Align(alignment: Alignment(-0.9 + (i * 0.13) % 1.8, 1.0 - v * 2.0),
                  child: Opacity(opacity: (1 - v).clamp(0.0, 1.0).toDouble(), child: Text(i.isEven ? '💗' : '💖', style: TextStyle(fontSize: 22.0 + (i % 3) * 6)))),
            ),
          ]))),
        ]),
      );
}

class Dots extends StatefulWidget {
  const Dots({super.key});
  @override State<Dots> createState() => _DotsS();
}

class _DotsS extends State<Dots> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))..repeat();
  @override void dispose() { c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: const Color(0xFF241730), borderRadius: BorderRadius.circular(18)),
        child: AnimatedBuilder(animation: c, builder: (_, __) => Row(mainAxisSize: MainAxisSize.min, children: [
          for (int i = 0; i < 3; i++) Padding(padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Opacity(opacity: 0.3 + 0.7 * ((math.sin(c.value * 2 * math.pi - i * 0.9) + 1) / 2), child: const CircleAvatar(radius: 4, backgroundColor: Colors.white70))),
        ])),
      );
}

class TypeText extends StatefulWidget {
  final String text; final VoidCallback? onTick;
  const TypeText(this.text, {super.key, this.onTick});
  @override State<TypeText> createState() => _TypeTextS();
}

class _TypeTextS extends State<TypeText> {
  int n = 0; Timer? t;
  @override
  void initState() {
    super.initState();
    t = Timer.periodic(const Duration(milliseconds: 22), (_) {
      if (!mounted) return;
      setState(() => n = math.min(widget.text.length, n + 3));
      widget.onTick?.call();
      if (n >= widget.text.length) t?.cancel();
    });
  }
  @override void dispose() { t?.cancel(); super.dispose(); }
  @override Widget build(BuildContext context) => Text(widget.text.substring(0, n), style: const TextStyle(height: 1.35));
}
