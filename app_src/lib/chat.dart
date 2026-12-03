import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'characters.dart';
import 'daily.dart';
import 'nudges.dart';
import 'charpage.dart';
import 'theme.dart';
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
  final String? scene, opening;
  const ChatScreen({super.key, required this.ch, this.scene, this.opening});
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
  final stars = <int, int>{};
  double fontSize = 16;
  bool plainBg = false, tip = false, showDown = false;
  int helpIdx = 0;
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
    sc.addListener(() {
      final far = sc.hasClients && sc.position.maxScrollExtent - sc.offset > 400;
      if (far != showDown && mounted) setState(() => showDown = far);
    });
    load();
  }

  @override
  void dispose() { UserStore.data.removeListener(_onUser); tts?.stop(); ctl.dispose(); sc.dispose(); super.dispose(); }

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      lang = p.getString('lang') ?? 'English';
      fontSize = p.getDouble('chat_font') ?? 16;
      plainBg = p.getBool('plain_bg') ?? false;
      tip = !(p.getBool('tip_chat') ?? false);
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
    final fresh = msgs.isEmpty;
    if (widget.scene != null) scene = widget.scene!;
    if (fresh && widget.opening != null) { msgs.insert(0, Msg('assistant', widget.opening!)); }
    else { msgs.insert(0, Msg('assistant', ch.greeting, local: true)); }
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
    if (s.contains('402')) return 'You are out of coins. Spin the wheel, invite friends or get more coins.';
    if (s.contains('403')) return 'This account is suspended.';
    if (s.contains('503')) return 'Servers are busy right now. Try again in a minute. No coin used.';
    if (s.contains('429')) return 'Slow down a little 😉 No coin used.';
    if (s.contains('TimeoutException')) return 'That took too long. Try again. No coin used.';
    return 'Failed: $e';
  }

  Future<Map<String, dynamic>> ai(List<Msg> hist, [String kind = 'msg']) async {
    final tok = await FirebaseAuth.instance.currentUser!.getIdToken();
    final h = hist.length > 20 ? hist.sublist(hist.length - 20) : hist;
    final r = await http.post(Uri.parse('$workerUrl/chat'),
        headers: {'Authorization': 'Bearer $tok', 'Content-Type': 'application/json'},
        body: jsonEncode({'name': ch.name, 'persona': ch.persona, 'nsfw': ch.nsfw, 'level': level, 'heat': heat, 'pname': pname, 'pdesc': pdesc,
          'lang': lang, 'away': away, 'pins': pins, 'scene': scene, 'kind': kind,
          'messages': h.map((m) => {'role': m.role, 'text': m.text}).toList()})).timeout(const Duration(seconds: 70));
    if (r.statusCode != 200) throw Exception('server ${r.statusCode}');
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    return {'charged': j['charged'] == true, 'reply': (j['reply'] as String).trim(), 'sugg': ((j['suggestions'] as List?) ?? []).map((e) => e.toString()).toList()};
  }

  Future<void> send([String? q, int cost = 1, int bonusXp = 0]) async {
    final text = (q ?? ctl.text).trim();
    if (text.isEmpty || busy) return;
    if (coins < cost) { outOfCoins(); return; }
    setState(() { msgs.add(Msg('user', text)); busy = true; if (q == null) ctl.clear(); });
    toEnd();
    try {
      final res = await ai(msgs, cost == 3 ? 'gift' : 'msg');
      final reply = res['reply'] as String;
      final charged = res['charged'] == true;
      final add = 1 + bonusXp;
      final b = fs.batch();   // 2 writes per message: chat doc (history inside) + user doc (coins)
      b.set(chat, {...ch.toMap(), 'log': logOf([...msgs, Msg('assistant', reply)]), 'last': reply, 'heat': heat, 'scene': scene,
        'updated': FieldValue.serverTimestamp(), 'xp': FieldValue.increment(add)}, SetOptions(merge: true));
      if (!charged) b.update(userRef, {'coins': FieldValue.increment(-cost), 'msgCount': FieldValue.increment(1), 'lastSeen': FieldValue.serverTimestamp()});
      try { await b.commit(); } catch (e) { if (!charged) rethrow; if (mounted) snack(context, 'Reply received, but your history could not be saved.'); }
      if (!mounted) return;
      maybeInvitePrompt(context);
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
        if (e.toString().contains('402')) outOfCoins();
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
      final res = await ai(msgs.sublist(0, msgs.length - 1), 'regen');
      final reply = res['reply'] as String;
      final charged = res['charged'] == true;
      final tmp = [...msgs]; tmp.last = Msg('assistant', reply);
      final b = fs.batch();
      b.set(chat, {'log': logOf(tmp), 'last': reply, 'updated': FieldValue.serverTimestamp()}, SetOptions(merge: true));
      if (!charged) b.update(userRef, {'coins': FieldValue.increment(-1), 'lastSeen': FieldValue.serverTimestamp()});
      try { await b.commit(); } catch (e) { if (!charged) rethrow; }
      if (mounted) setState(() { msgs.last.text = reply; msgs.last.fresh = true; final sg = res['sugg'] as List<String>; sugg = sg.isNotEmpty ? sg : defaults; });
    } catch (e) {
      if (mounted) { snack(context, friendly(e)); if (e.toString().contains('402')) outOfCoins(); }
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

  void pickScene() => showModalBottomSheet(context: context, backgroundColor: const Color(0xFF161432), builder: (_) => SafeArea(child: ListView(shrinkWrap: true, children: [
        const Padding(padding: EdgeInsets.all(16), child: Text('🎬 Set the scene', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
        for (final s in scenes) ListTile(title: Text(s), trailing: scene == s ? const Icon(Icons.check, color: Color(0xFFFF3FA4)) : null,
            onTap: () { Navigator.pop(context); setState(() => scene = s); snack(context, 'Scene: $s'); }),
        if (scene.isNotEmpty) ListTile(title: const Text('Clear scene'), onTap: () { Navigator.pop(context); setState(() => scene = ''); }),
      ])));

  void giftSheet() => showModalBottomSheet(context: context, backgroundColor: const Color(0xFF161432), builder: (_) => SafeArea(child: Padding(
        padding: const EdgeInsets.all(16), child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('🎁 Send a gift', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const Text('3 🪙 each • +5 love XP', style: TextStyle(color: Colors.white54)),
          const SizedBox(height: 12),
          Wrap(spacing: 12, runSpacing: 12, children: [for (final g in gifts) GestureDetector(
            onTap: () { Navigator.pop(context); Log.e('gift'); send('*gives ${ch.name} ${g[1]}* ${g[0]}', 3, 5); },
            child: Container(width: 90, padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: const Color(0xFF211D52), borderRadius: BorderRadius.circular(16)),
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

  Future<void> feedbackDialog() async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: const Text('Feedback'),
      content: TextField(controller: c, maxLines: 4, maxLength: 300, decoration: const InputDecoration(hintText: 'What went wrong, or what did you love?')),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Send'))]));
    if (ok == true && c.text.trim().isNotEmpty) {
      Log.e('feedback', {'char': ch.id, 't': c.text.trim()});
      if (mounted) snack(context, 'Thanks for the feedback! 💗');
    }
  }

  String get myName => pname.isNotEmpty ? pname : (FirebaseAuth.instance.currentUser?.displayName ?? 'You').split(' ').first;

  Widget avatarFor(bool me) {
    final photo = (UserStore.data.value?['photo'] ?? FirebaseAuth.instance.currentUser?.photoURL)?.toString();
    return CircleAvatar(radius: 16, backgroundColor: me ? kCard2 : ch.c,
        backgroundImage: me && photo != null ? NetworkImage(photo) : null,
        child: me ? (photo == null ? const Icon(Icons.person, size: 18) : null) : ClipOval(child: SizedBox(width: 32, height: 32, child: CharImg(ch))));
  }

  void helpReply() {
    final s = sugg.isNotEmpty ? sugg : defaults;
    ctl.text = s[helpIdx % s.length]; helpIdx++;
    ctl.selection = TextSelection.collapsed(offset: ctl.text.length);
    HapticFeedback.selectionClick();
  }

  Future<void> togglePlain() async {
    setState(() => plainBg = !plainBg);
    (await SharedPreferences.getInstance()).setBool('plain_bg', plainBg);
  }

  void fontSheet() => showModalBottomSheet(context: context, backgroundColor: kCard, builder: (_) => StatefulBuilder(builder: (c, set) => SafeArea(child: Padding(
        padding: const EdgeInsets.all(20), child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Text size', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          Slider(value: fontSize, min: 14, max: 24, divisions: 10, activeColor: kPink, label: fontSize.toStringAsFixed(0),
              onChanged: (v) { set(() {}); setState(() => fontSize = v); },
              onChangeEnd: (v) async => (await SharedPreferences.getInstance()).setDouble('chat_font', v)),
          Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: const Color(0xF2331E6E), borderRadius: BorderRadius.circular(16)),
              child: Text.rich(TextSpan(style: TextStyle(fontSize: fontSize, height: 1.5, color: Colors.white), children: richSpans('*smiles and leans closer* "This is how your messages will look."', const Color(0xFFD7C8FF))))),
        ])))));

  Widget tipBanner() => Container(
        margin: const EdgeInsets.fromLTRB(12, 6, 12, 0), padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        decoration: BoxDecoration(color: kCard2, borderRadius: BorderRadius.circular(14), border: Border.all(color: kBorder)),
        child: Row(children: [
          const Text('💡', style: TextStyle(fontSize: 20)), const SizedBox(width: 10),
          const Expanded(child: Text('Tip: tap Help Me Reply for ideas. Use ⚙ to change heat, set the scene and text size.', style: TextStyle(fontSize: 12.5, color: kLav))),
          InkWell(onTap: () async { setState(() => tip = false); (await SharedPreferences.getInstance()).setBool('tip_chat', true); }, child: const Padding(padding: EdgeInsets.all(6), child: Icon(Icons.close, size: 18))),
        ]));

  Widget lowCoins() => Container(
        margin: const EdgeInsets.fromLTRB(12, 4, 12, 4), padding: const EdgeInsets.fromLTRB(12, 4, 6, 4),
        decoration: BoxDecoration(color: const Color(0x33FFB84D), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0x66FFB84D))),
        child: Row(children: [
          const Text('🪙', style: TextStyle(fontSize: 18)), const SizedBox(width: 8),
          Expanded(child: Text(coins <= 0 ? 'You are out of coins.' : 'Only $coins coin${coins == 1 ? '' : 's'} left.', style: const TextStyle(fontSize: 13))),
          TextButton(onPressed: () {
            final d = UserStore.data.value;
            if (d != null && dailyReady(d)) { claimDaily(context, d); } else { Navigator.push(context, MaterialPageRoute(builder: (_) => const StoreScreen())); }
          }, child: Text(dailyReady(UserStore.data.value) ? 'Spin free 🎡' : 'Get coins')),
        ]));

  Widget tool(IconData i, VoidCallback f) => InkWell(onTap: f, borderRadius: BorderRadius.circular(12), child: Container(
        width: 44, height: 40, decoration: BoxDecoration(color: kCard.withOpacity(0.85), borderRadius: BorderRadius.circular(12), border: Border.all(color: kBorder)), child: Icon(i, color: kLav, size: 22)));

  Widget bubble(Msg m, int i) {
    final me = m.role == 'user';
    final isLast = i == msgs.length - 1;
    return TweenAnimationBuilder<double>(
      key: ValueKey('$i-${m.role}'), tween: Tween(begin: 0, end: 1), duration: const Duration(milliseconds: 320),
      builder: (c, v, child) => Opacity(opacity: v, child: Transform.translate(offset: Offset(me ? (1 - v) * 20 : -(1 - v) * 20, 0), child: child)),
      child: Align(
        alignment: me ? Alignment.centerRight : Alignment.centerLeft,
        child: Column(crossAxisAlignment: me ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 8, bottom: 4), child: Row(mainAxisSize: MainAxisSize.min, children: me
              ? [Text(myName, style: const TextStyle(color: kLav, fontWeight: FontWeight.w800, fontSize: 13)), const SizedBox(width: 8), avatarFor(true)]
              : [avatarFor(false), const SizedBox(width: 8), Text(ch.name, style: const TextStyle(color: kLav, fontWeight: FontWeight.w800, fontSize: 13))])),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.88),
            decoration: BoxDecoration(
              color: me ? const Color(0xF22B49B8) : const Color(0xF2331E6E),
              borderRadius: BorderRadius.only(topLeft: const Radius.circular(18), topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(me ? 18 : 4), bottomRight: Radius.circular(me ? 4 : 18))),
            child: (!me && m.fresh && isLast)
                ? TypeText(m.text, size: fontSize, onTick: () { if (sc.hasClients) sc.jumpTo(sc.position.maxScrollExtent); })
                : SelectableText.rich(TextSpan(style: TextStyle(height: 1.5, fontSize: fontSize, color: Colors.white), children: richSpans(m.text, me ? const Color(0xFFC9D6FF) : const Color(0xFFD7C8FF)))),
          ),
          if (!me && !busy) Padding(padding: const EdgeInsets.only(top: 4), child: Row(mainAxisSize: MainAxisSize.min, children: [
            InkWell(onTap: () => speak(m.text), child: const Padding(padding: EdgeInsets.all(6), child: Icon(Icons.volume_up_outlined, size: 20, color: kLav))),
            if (isLast && !m.local) ...[
              InkWell(onTap: regen, child: const Padding(padding: EdgeInsets.all(6), child: Icon(Icons.sync, size: 20, color: kLav))),
              for (int s = 1; s <= 5; s++) InkWell(onTap: () { setState(() => stars[i] = s); Log.e('rate_$s'); },
                  child: Icon((stars[i] ?? 0) >= s ? Icons.star : Icons.star_border, size: 24, color: kViolet)),
              const SizedBox(width: 8),
              InkWell(onTap: feedbackDialog, child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: const Color(0x3329D3FF), borderRadius: BorderRadius.circular(6)),
                  child: const Text('Feedback', style: TextStyle(color: Color(0xFF6FE3FF), fontWeight: FontWeight.w800, fontSize: 12)))),
            ],
          ])),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          backgroundColor: kNav.withOpacity(0.94),
          titleSpacing: 0,
          title: Row(children: [
            IconButton(icon: const Icon(Icons.menu_book_outlined, color: kPink), tooltip: 'Memory', onPressed: editPins),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(ch.name, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              Text(ch.nsfw ? '💗 Lv $level ${loveTitle(level)} · ${heatIcons[heat]}' : '💗 Lv $level ${loveTitle(level)}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: kPink)),
            ])),
          ]),
          actions: [
            Container(margin: const EdgeInsets.only(right: 6), padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(12)),
                child: Text('🪙 $coins', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
            GestureDetector(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CharPage(ch: ch))),
                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: CircleAvatar(radius: 16, backgroundColor: ch.c, child: ClipOval(child: SizedBox(width: 32, height: 32, child: CharImg(ch)))))),
            PopupMenuButton<String>(
              icon: const Icon(Icons.settings_outlined, color: kPink), color: kCard2,
              onSelected: (v) {
                if (v == 'reset') reset();
                if (v == 'scene') pickScene();
                if (v == 'font') fontSheet();
                if (v == 'bg') togglePlain();
                if (v == 'pins') editPins();
                if (v.startsWith('heat')) { setState(() => heat = int.parse(v.substring(4))); snack(context, 'Heat: ${heatIcons[heat]}'); }
                if (v == 'report') { Log.e('report', {'char': ch.id}); snack(context, 'Thanks, we will review this character.'); }
              },
              itemBuilder: (_) => [
                if (ch.nsfw) ...[for (int i = 1; i <= 3; i++) PopupMenuItem(value: 'heat$i', child: Text('${heat == i ? '✓ ' : ''}Heat: ${heatIcons[i]}'))],
                const PopupMenuItem(value: 'font', child: Text('Aa  Text size')),
                PopupMenuItem(value: 'bg', child: Text(plainBg ? '🖼  Show background' : '🌑  Plain background')),
                const PopupMenuItem(value: 'scene', child: Text('🎬 Set the scene')),
                const PopupMenuItem(value: 'pins', child: Text('🧠 Memory')),
                const PopupMenuItem(value: 'reset', child: Text('Start over')),
                const PopupMenuItem(value: 'report', child: Text('Report character')),
              ]),
          ],
          bottom: PreferredSize(preferredSize: const Size.fromHeight(3), child: LinearProgressIndicator(value: (xp % 15) / 15, minHeight: 3, color: kPink, backgroundColor: Colors.white10)),
        ),
        body: Stack(children: [
          Positioned.fill(child: Stack(fit: StackFit.expand, children: [
            if (!plainBg) ImageFiltered(imageFilter: ImageFilter.blur(sigmaX: 6, sigmaY: 6), child: CharImg(ch)),
            Container(color: plainBg ? kBg : const Color(0xCC060521)),
          ])),
          Column(children: [
            if (tip) tipBanner(),
            Expanded(child: loading ? const Center(child: CircularProgressIndicator()) : ListView.builder(
              controller: sc, padding: const EdgeInsets.fromLTRB(12, 4, 12, 8), itemCount: msgs.length + (busy ? 1 : 0),
              itemBuilder: (c, i) => i == msgs.length
                  ? const Align(alignment: Alignment.centerLeft, child: Padding(padding: EdgeInsets.all(10), child: Dots()))
                  : bubble(msgs[i], i),
            )),
            if (coins <= 3 && !loading) lowCoins(),
            if (!busy && !loading) SizedBox(height: 42, child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: ListView(key: ValueKey(sugg.join('|')), scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 10), children: [
                for (final q in (sugg.isEmpty ? defaults : sugg)) Padding(padding: const EdgeInsets.only(right: 8, top: 3, bottom: 3),
                    child: ActionChip(backgroundColor: kCard2.withOpacity(0.9), side: const BorderSide(color: kBorder),
                        label: Text(q, style: const TextStyle(fontSize: 13)), onPressed: () { HapticFeedback.selectionClick(); send(q); })),
              ]))),
            Padding(padding: const EdgeInsets.fromLTRB(12, 2, 12, 6), child: Row(children: [
              tool(Icons.theater_comedy_outlined, () => showPersonaEditor(context, UserStore.data.value ?? {})),
              const SizedBox(width: 8),
              tool(Icons.collections_outlined, () => Navigator.push(context, MaterialPageRoute(builder: (_) => CharPage(ch: ch)))),
              const Spacer(),
              InkWell(onTap: helpReply, borderRadius: BorderRadius.circular(12), child: Container(height: 40, padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(color: const Color(0x3329D3FF), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFF29D3FF))),
                  child: const Row(children: [Icon(Icons.lightbulb_outline, size: 20, color: Color(0xFF6FE3FF)), SizedBox(width: 6), Text('Help Me Reply', style: TextStyle(color: Color(0xFF6FE3FF), fontWeight: FontWeight.w800))]))),
            ])),
            SafeArea(child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              child: Row(children: [
                Expanded(child: TextField(controller: ctl, minLines: 1, maxLines: 4, textCapitalization: TextCapitalization.sentences, inputFormatters: [LengthLimitingTextInputFormatter(1000)],
                    decoration: InputDecoration(hintText: 'Enter to send text.', hintStyle: const TextStyle(color: kLav), filled: true, fillColor: kBg.withOpacity(0.85),
                        prefixIcon: IconButton(onPressed: busy ? null : giftSheet, icon: const Text('🎁', style: TextStyle(fontSize: 20))),
                        suffixIcon: IconButton(onPressed: busy ? null : () => send(), icon: const Icon(Icons.send_rounded, color: kPink)),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: kBorder, width: 1.5)),
                        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: kPink, width: 1.5))))),
              ]),
            )),
          ]),
          if (showDown) Positioned(right: 14, bottom: 150, child: FloatingActionButton.small(backgroundColor: kCard2, onPressed: toEnd, child: const Icon(Icons.keyboard_arrow_down, color: kPink))),
          if (burst) Positioned.fill(child: IgnorePointer(child: Stack(children: [
            Center(child: Text('💗 ${loveTitle(level)}!', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, shadows: [Shadow(blurRadius: 16, color: kPink)]))),
            for (int i = 0; i < 14; i++) TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1), duration: Duration(milliseconds: 1400 + i * 60),
              builder: (c, v, _) => Align(alignment: Alignment(-0.9 + (i * 0.13) % 1.8, 1.0 - v * 2.0),
                  child: Opacity(opacity: (1 - v).clamp(0.0, 1.0).toDouble(), child: Text(i.isEven ? '💗' : '💖', style: TextStyle(fontSize: 22.0 + (i % 3) * 6)))),
            ),
          ]))),
        ]),
      );
}

/// *actions* are italic and softer, "dialogue" is bold white, narration stays normal.
List<InlineSpan> richSpans(String t, Color act) {
  final out = <InlineSpan>[];
  int i = 0;
  for (final m in RegExp(r'\*([^*]+)\*|"([^"]+)"|“([^”]+)”').allMatches(t)) {
    if (m.start > i) out.add(TextSpan(text: t.substring(i, m.start)));
    if (m.group(1) != null) {
      out.add(TextSpan(text: m.group(1), style: TextStyle(fontStyle: FontStyle.italic, color: act)));
    } else {
      out.add(TextSpan(text: m.group(0), style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.white)));
    }
    i = m.end;
  }
  if (i < t.length) out.add(TextSpan(text: t.substring(i)));
  return out;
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
        decoration: BoxDecoration(color: const Color(0xFF1B1840), borderRadius: BorderRadius.circular(18)),
        child: AnimatedBuilder(animation: c, builder: (_, __) => Row(mainAxisSize: MainAxisSize.min, children: [
          for (int i = 0; i < 3; i++) Padding(padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Opacity(opacity: 0.3 + 0.7 * ((math.sin(c.value * 2 * math.pi - i * 0.9) + 1) / 2), child: const CircleAvatar(radius: 4, backgroundColor: Colors.white70))),
        ])),
      );
}

class TypeText extends StatefulWidget {
  final String text; final VoidCallback? onTick; final double size;
  const TypeText(this.text, {super.key, this.onTick, this.size = 16});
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
  @override Widget build(BuildContext context) => Text.rich(TextSpan(style: TextStyle(height: 1.5, fontSize: widget.size, color: Colors.white), children: richSpans(widget.text.substring(0, n), const Color(0xFFD7C8FF))));
}
