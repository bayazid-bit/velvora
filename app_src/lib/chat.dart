import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'characters.dart';
import 'config.dart';
import 'profile.dart';
import 'util.dart';

class Msg {
  String? id; String role, text;
  Msg(this.id, this.role, this.text);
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
  int coins = 0, xp = 0;
  String pname = '', pdesc = '';
  StreamSubscription? sub;
  Char get ch => widget.ch;
  int get level => xp ~/ 15 + 1;
  DocumentReference<Map<String, dynamic>> get chat => fs.collection('users').doc(uid).collection('chats').doc(ch.id);
  DocumentReference<Map<String, dynamic>> get userRef => fs.collection('users').doc(uid);
  static const quick = ['😘 Flirt with me', 'Tell me about you', 'Surprise me', 'Continue…'];

  @override
  void initState() {
    super.initState();
    sub = userRef.snapshots().listen((s) {
      final d = s.data();
      if (d != null && mounted) setState(() { coins = ((d['coins'] ?? 0) as num).toInt(); pname = (d['pname'] ?? '').toString(); pdesc = (d['pdesc'] ?? '').toString(); });
    });
    load();
  }

  @override
  void dispose() { sub?.cancel(); ctl.dispose(); sc.dispose(); super.dispose(); }

  Future<void> load() async {
    try {
      final meta = await chat.get();
      xp = ((meta.data()?['xp'] ?? 0) as num).toInt();
      final q = await chat.collection('msgs').orderBy('t', descending: true).limit(40).get();
      msgs.addAll(q.docs.reversed.map((d) => Msg(d.id, d['role'].toString(), d['text'].toString())));
    } catch (_) {}
    if (msgs.isEmpty) msgs.add(Msg(null, 'assistant', ch.greeting));
    if (mounted) setState(() => loading = false);
    toEnd();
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

  Future<String> ai(List<Msg> hist) async {
    final tok = await FirebaseAuth.instance.currentUser!.getIdToken();
    final h = hist.length > 20 ? hist.sublist(hist.length - 20) : hist;
    final r = await http.post(Uri.parse('$workerUrl/chat'),
        headers: {'Authorization': 'Bearer $tok', 'Content-Type': 'application/json'},
        body: jsonEncode({'name': ch.name, 'persona': ch.persona, 'nsfw': ch.nsfw, 'level': level, 'pname': pname, 'pdesc': pdesc,
          'messages': h.map((m) => {'role': m.role, 'text': m.text}).toList()})).timeout(const Duration(seconds: 70));
    if (r.statusCode != 200) throw Exception('server ${r.statusCode}');
    return (jsonDecode(r.body)['reply'] as String).trim();
  }

  Future<void> send([String? q]) async {
    final text = (q ?? ctl.text).trim();
    if (text.isEmpty || busy) return;
    if (coins < 1) { outOfCoins(); return; }
    setState(() { msgs.add(Msg(null, 'user', text)); busy = true; if (q == null) ctl.clear(); });
    toEnd();
    try {
      final reply = await ai(msgs);
      final now = DateTime.now().millisecondsSinceEpoch;
      final uRef = chat.collection('msgs').doc(), bRef = chat.collection('msgs').doc();
      final newXp = xp + 1;
      final b = fs.batch();
      b.set(uRef, {'role': 'user', 'text': text, 't': Timestamp.fromMillisecondsSinceEpoch(now)});
      b.set(bRef, {'role': 'assistant', 'text': reply, 't': Timestamp.fromMillisecondsSinceEpoch(now + 1)});
      b.set(chat, {...ch.toMap(), 'last': reply, 'updated': FieldValue.serverTimestamp(), 'xp': FieldValue.increment(1)}, SetOptions(merge: true));
      b.update(userRef, {'coins': FieldValue.increment(-1), 'msgCount': FieldValue.increment(1), 'lastSeen': FieldValue.serverTimestamp()});
      await b.commit();
      if (!mounted) return;
      final up = newXp % 15 == 0;
      setState(() { msgs.last.id = uRef.id; msgs.add(Msg(bRef.id, 'assistant', reply)); xp = newXp; if (up) burst = true; });
      if (up) {
        HapticFeedback.mediumImpact();
        Future.delayed(const Duration(milliseconds: 2200), () { if (mounted) setState(() => burst = false); });
      }
    } catch (e) {
      if (mounted) {
        setState(() { msgs.removeLast(); if (q == null) ctl.text = text; });
        snack(context, 'Failed: $e');
      }
    }
    if (mounted) setState(() => busy = false);
    toEnd();
  }

  Future<void> regen() async {
    if (busy || msgs.length < 2 || msgs.last.role != 'assistant' || msgs.last.id == null) return;
    if (coins < 1) { outOfCoins(); return; }
    final last = msgs.last;
    setState(() => busy = true);
    try {
      final reply = await ai(msgs.sublist(0, msgs.length - 1));
      final b = fs.batch();
      b.update(chat.collection('msgs').doc(last.id), {'text': reply});
      b.set(chat, {'last': reply, 'updated': FieldValue.serverTimestamp()}, SetOptions(merge: true));
      b.update(userRef, {'coins': FieldValue.increment(-1), 'lastSeen': FieldValue.serverTimestamp()});
      await b.commit();
      if (mounted) setState(() => last.text = reply);
    } catch (e) {
      if (mounted) snack(context, 'Failed: $e');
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
      final q = await chat.collection('msgs').limit(400).get();
      final b = fs.batch();
      for (final d in q.docs) { b.delete(d.reference); }
      b.delete(chat);
      await b.commit();
      if (mounted) setState(() { msgs.clear(); msgs.add(Msg(null, 'assistant', ch.greeting)); xp = 0; });
    } catch (e) { if (mounted) snack(context, 'Failed: $e'); }
  }

  Widget bubble(Msg m, int i) {
    final me = m.role == 'user';
    final isLast = i == msgs.length - 1;
    return TweenAnimationBuilder<double>(
      key: ValueKey('${m.id ?? i}-${m.role}'), tween: Tween(begin: 0, end: 1), duration: const Duration(milliseconds: 320),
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
            child: SelectableText(m.text, style: const TextStyle(height: 1.35)),
          ),
          if (!me && isLast && m.id != null && !busy)
            InkWell(onTap: regen, child: const Padding(padding: EdgeInsets.fromLTRB(6, 0, 6, 6), child: Text('🔄 Regenerate (1 🪙)', style: TextStyle(fontSize: 12, color: Colors.white54)))),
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
              Text('💗 Lv $level', style: const TextStyle(fontSize: 11, color: Color(0xFFFF2D75))),
            ])),
          ]),
          actions: [
            Center(child: Text('🪙 $coins', style: const TextStyle(fontWeight: FontWeight.bold))),
            PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'reset') reset();
                if (v == 'report') { Log.e('report', {'char': ch.id}); snack(context, 'Thanks, we will review this character.'); }
              },
              itemBuilder: (_) => const [PopupMenuItem(value: 'reset', child: Text('Start over')), PopupMenuItem(value: 'report', child: Text('Report character'))]),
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
            if (!busy && !loading) SizedBox(height: 40, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 10), children: [
              for (final q in quick) Padding(padding: const EdgeInsets.only(right: 8), child: ActionChip(label: Text(q, style: const TextStyle(fontSize: 12)), onPressed: () => send(q))),
            ])),
            SafeArea(child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
              child: Row(children: [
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
            const Center(child: Text('💗 Love level up!', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, shadows: [Shadow(blurRadius: 16, color: Color(0xFFFF2D75))]))),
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
