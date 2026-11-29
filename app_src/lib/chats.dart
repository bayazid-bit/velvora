import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'characters.dart';
import 'chat.dart';
import 'store.dart';
import 'theme.dart';
import 'util.dart';

class ChatsTab extends StatefulWidget {
  const ChatsTab({super.key});
  @override State<ChatsTab> createState() => _CT();
}

class _CT extends State<ChatsTab> {
  int tab = 0;
  bool unseen = false;
  String ann = '';

  @override
  void initState() {
    super.initState();
    () async {
      final cfg = await appCfg();
      final p = await SharedPreferences.getInstance();
      ann = (cfg['announce'] ?? '').toString();
      if (mounted) setState(() => unseen = ann.isNotEmpty && p.getString('seen_ann') != ann);
    }();
  }

  Widget header(String t, int i, {bool dot = false}) => GestureDetector(
        onTap: () async {
          setState(() => tab = i);
          if (i == 1 && ann.isNotEmpty) { (await SharedPreferences.getInstance()).setString('seen_ann', ann); if (mounted) setState(() => unseen = false); }
        },
        child: Padding(padding: const EdgeInsets.only(right: 24), child: Stack(clipBehavior: Clip.none, children: [
          Container(padding: const EdgeInsets.only(bottom: 6), decoration: BoxDecoration(border: Border(bottom: BorderSide(color: tab == i ? kPink : Colors.transparent, width: 2.5))),
              child: Text(t, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: tab == i ? kPink : kLav.withOpacity(0.7)))),
          if (dot) Positioned(top: -4, right: -8, child: Container(width: 8, height: 8, decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle))),
        ])),
      );

  Widget recent() => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: fs.collection('users').doc(uid).collection('chats').orderBy('updated', descending: true).snapshots(),
        builder: (c, s) {
          final docs = s.data?.docs ?? [];
          if (docs.isEmpty) return const Center(child: Text('No chats yet.\nPick someone you like on Home 💕', textAlign: TextAlign.center, style: TextStyle(fontSize: 16, color: kLav)));
          return ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 20), children: [
            for (final d in docs) Builder(builder: (c) {
              final ch = Char.fromMap(d.id, d.data());
              final t = (d.data()['updated'] as Timestamp?)?.toDate();
              return GestureDetector(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(ch: ch))),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(16)),
                  child: Row(children: [
                    Container(padding: const EdgeInsets.all(2), decoration: const BoxDecoration(shape: BoxShape.circle, gradient: kGrad),
                        child: CircleAvatar(radius: 28, backgroundColor: ch.c, child: ClipOval(child: SizedBox(width: 56, height: 56, child: CharImg(ch))))),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text(ch.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
                        if (t != null) Text(fmtTime(t), style: const TextStyle(fontSize: 11, color: kLav)),
                      ]),
                      const SizedBox(height: 4),
                      Row(children: [
                        Expanded(child: Text(((d.data()['last'] ?? '') as String).replaceAll('\n', ' '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: kLav.withOpacity(0.8)))),
                        PopupMenuButton<String>(
                          padding: EdgeInsets.zero, color: kCard2, icon: const Icon(Icons.more_horiz, size: 20),
                          onSelected: (v) async { if (v == 'del') { try { await d.reference.delete(); } catch (_) {} } },
                          itemBuilder: (_) => const [PopupMenuItem(value: 'del', child: Text('🗑 Delete chat'))]),
                      ]),
                    ])),
                  ]),
                ),
              );
            }),
          ]);
        },
      );

  Widget notifications() => FutureBuilder<Map<String, dynamic>>(future: appCfg(), builder: (c, a) {
        final items = <Map<String, dynamic>>[];
        final an = (a.data?['announce'] ?? '').toString();
        if (an.isNotEmpty) items.add({'emoji': '📣', 'title': 'Announcement', 'text': an});
        for (final e in ((a.data?['events'] as List?) ?? [])) { items.add(Map<String, dynamic>.from(e as Map)); }
        if (items.isEmpty) return const Center(child: Text('You are all caught up ✨', style: TextStyle(color: kLav)));
        return ListView(padding: const EdgeInsets.all(14), children: [for (final e in items) Container(
          margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(16)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Text((e['emoji'] ?? '🔔').toString(), style: const TextStyle(fontSize: 26)), const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text((e['title'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w800)), const SizedBox(height: 3), Text((e['text'] ?? '').toString(), style: const TextStyle(color: kLav))]))]))]);
      });

  @override
  Widget build(BuildContext context) => SafeArea(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 18, 16, 10), child: Row(children: [header('Recent Chat', 0), header('Notifications', 1, dot: unseen)])),
        Expanded(child: tab == 0 ? recent() : notifications()),
      ]));
}
