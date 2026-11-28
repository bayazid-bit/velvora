import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'characters.dart';
import 'config.dart';
import 'profile.dart';
import 'util.dart';

class ChatScreen extends StatefulWidget {
  final Char ch;
  const ChatScreen({super.key, required this.ch});
  @override State<ChatScreen> createState() => _CS();
}

class _CS extends State<ChatScreen> {
  final msgs = <Map<String, String>>[];
  final ctl = TextEditingController();
  final sc = ScrollController();
  bool busy = false, loading = true;
  int coins = 0;
  StreamSubscription? sub;
  Char get ch => widget.ch;
  DocumentReference<Map<String, dynamic>> get chat => fs.collection('users').doc(uid).collection('chats').doc(ch.id);

  @override
  void initState() {
    super.initState();
    sub = fs.collection('users').doc(uid).snapshots().listen((s) {
      if (mounted) setState(() => coins = ((s.data()?['coins'] ?? 0) as num).toInt());
    });
    load();
  }

  @override
  void dispose() { sub?.cancel(); ctl.dispose(); sc.dispose(); super.dispose(); }

  Future<void> load() async {
    try {
      final q = await chat.collection('msgs').orderBy('t', descending: true).limit(40).get();
      msgs.addAll(q.docs.reversed.map((d) => {'role': d['role'].toString(), 'text': d['text'].toString()}));
    } catch (_) {}
    if (msgs.isEmpty) msgs.add({'role': 'assistant', 'text': ch.greeting});
    if (mounted) setState(() => loading = false);
    toEnd();
  }

  void toEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (sc.hasClients) sc.animateTo(sc.position.maxScrollExtent + 200, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      });

  Future<void> send() async {
    final text = ctl.text.trim();
    if (text.isEmpty || busy) return;
    if (coins < 1) {
      showDialog(context: context, builder: (_) => AlertDialog(
        title: const Text('Out of coins 🪙'),
        content: const Text('Claim your daily bonus, invite friends, or get more coins.'),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
          FilledButton(onPressed: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const StoreScreen())); }, child: const Text('Get coins'))],
      ));
      return;
    }
    setState(() { msgs.add({'role': 'user', 'text': text}); busy = true; ctl.clear(); });
    toEnd();
    try {
      final tok = await FirebaseAuth.instance.currentUser!.getIdToken();
      final r = await http.post(Uri.parse('$workerUrl/chat'),
          headers: {'Authorization': 'Bearer $tok', 'Content-Type': 'application/json'},
          body: jsonEncode({'name': ch.name, 'persona': ch.persona, 'nsfw': ch.nsfw, 'messages': msgs.length > 16 ? msgs.sublist(msgs.length - 16) : msgs}))
          .timeout(const Duration(seconds: 60));
      if (r.statusCode != 200) throw Exception('server ${r.statusCode}');
      final reply = (jsonDecode(r.body)['reply'] as String).trim();
      final now = DateTime.now().millisecondsSinceEpoch;
      final b = fs.batch();
      b.set(chat.collection('msgs').doc(), {'role': 'user', 'text': text, 't': Timestamp.fromMillisecondsSinceEpoch(now)});
      b.set(chat.collection('msgs').doc(), {'role': 'assistant', 'text': reply, 't': Timestamp.fromMillisecondsSinceEpoch(now + 1)});
      b.set(chat, {...ch.toMap(), 'last': reply, 'updated': FieldValue.serverTimestamp()});
      b.update(fs.collection('users').doc(uid), {'coins': FieldValue.increment(-1), 'msgCount': FieldValue.increment(1), 'lastSeen': FieldValue.serverTimestamp()});
      await b.commit();
      if (mounted) setState(() => msgs.add({'role': 'assistant', 'text': reply}));
    } catch (e) {
      if (mounted) {
        setState(() { msgs.removeLast(); ctl.text = text; });
        snack(context, 'Message failed, no coin used. Try again.');
      }
    }
    if (mounted) setState(() => busy = false);
    toEnd();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          backgroundColor: ch.c.withOpacity(0.35),
          title: Row(children: [CircleAvatar(backgroundColor: ch.c, child: Text(ch.emoji)), const SizedBox(width: 10),
            Expanded(child: Text(ch.name, overflow: TextOverflow.ellipsis))]),
          actions: [
            Center(child: Padding(padding: const EdgeInsets.only(right: 4), child: Text('🪙 $coins', style: const TextStyle(fontWeight: FontWeight.bold)))),
            IconButton(icon: const Icon(Icons.flag_outlined), tooltip: 'Report', onPressed: () { Log.e('report', {'char': ch.id}); snack(context, 'Thanks, we will review this character.'); }),
          ],
        ),
        body: Column(children: [
          Expanded(child: loading ? const Center(child: CircularProgressIndicator()) : ListView.builder(
            controller: sc, padding: const EdgeInsets.all(12), itemCount: msgs.length + (busy ? 1 : 0),
            itemBuilder: (c, i) {
              if (i == msgs.length) return const Align(alignment: Alignment.centerLeft, child: Padding(padding: EdgeInsets.all(8), child: Text('typing…', style: TextStyle(color: Colors.white54))));
              final m = msgs[i]; final me = m['role'] == 'user';
              return Align(
                alignment: me ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 4), padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
                  decoration: BoxDecoration(
                    color: me ? null : const Color(0xFF241730),
                    gradient: me ? const LinearGradient(colors: [Color(0xFFE91E63), Color(0xFF9C27B0)]) : null,
                    borderRadius: BorderRadius.only(topLeft: const Radius.circular(18), topRight: const Radius.circular(18),
                        bottomLeft: Radius.circular(me ? 18 : 4), bottomRight: Radius.circular(me ? 4 : 18))),
                  child: SelectableText(m['text'] ?? ''),
                ),
              );
            },
          )),
          SafeArea(child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
            child: Row(children: [
              Expanded(child: TextField(controller: ctl, minLines: 1, maxLines: 4, textCapitalization: TextCapitalization.sentences,
                  onSubmitted: (_) => send(),
                  decoration: InputDecoration(hintText: 'Message ${ch.name}…', filled: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(26), borderSide: BorderSide.none)))),
              const SizedBox(width: 8),
              IconButton.filled(onPressed: busy ? null : send, icon: const Icon(Icons.send)),
            ]),
          )),
        ]),
      );
}
