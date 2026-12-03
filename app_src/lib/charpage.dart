import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:share_plus/share_plus.dart';
import 'characters.dart';
import 'config.dart';
import 'scenarios.dart';
import 'chat.dart';
import 'create.dart';
import 'profile.dart';
import 'util.dart';

const _pink = Color(0xFFFF3FA4);
const _violet = Color(0xFF8E2DE2);
const unlockCost = 8;

Future<void> _fav(String id, bool fav) async {
  final r = fs.collection('users').doc(uid).collection('favs').doc(id);
  try { fav ? await r.delete() : await r.set({'t': FieldValue.serverTimestamp()}); } catch (_) {}
}

class CharPage extends StatelessWidget {
  final Char ch;
  const CharPage({super.key, required this.ch});

  Future<void> unlock(BuildContext c, int i) async {
    try {
      final u = await fs.collection('users').doc(uid).get();
      final coins = ((u.data()?['coins'] ?? 0) as num).toInt();
      if (coins < unlockCost) {
        if (c.mounted) { Navigator.pop(c); Navigator.push(c, MaterialPageRoute(builder: (_) => const StoreScreen())); }
        return;
      }
      final id = '${ch.id}_$i';
      final b = fs.batch();
      b.set(fs.collection('users').doc(uid).collection('unlocks').doc(id), {'char': ch.id, 'i': i, 't': FieldValue.serverTimestamp()});
      b.update(fs.collection('users').doc(uid), {'coins': FieldValue.increment(-unlockCost), 'unlock': id});
      await b.commit();
      Log.e('unlock', {'id': id});
      if (c.mounted) { Navigator.pop(c); snack(c, '🔓 Photo unlocked!'); }
    } catch (e) {
      if (c.mounted) snack(c, 'Failed: $e');
    }
  }

  void view(BuildContext c, String url) => showDialog(context: c, builder: (_) => Dialog(
        backgroundColor: Colors.black, insetPadding: EdgeInsets.zero,
        child: Stack(children: [
          InteractiveViewer(child: Image.network(url, fit: BoxFit.contain, width: double.infinity, height: double.infinity)),
          Positioned(top: 30, right: 10, child: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(c))),
        ])));

  void lockedSheet(BuildContext c, int i, int need) => showModalBottomSheet(context: c, backgroundColor: const Color(0xFF161432),
      builder: (_) => Padding(padding: const EdgeInsets.all(22), child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('🔒 Private photo', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
        const SizedBox(height: 8),
        Text('${ch.name} will show you this one when your love level reaches $need, or you can unlock it right now.', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
        const SizedBox(height: 18),
        SizedBox(width: double.infinity, height: 50, child: FilledButton(onPressed: () => unlock(c, i), child: Text('Unlock for $unlockCost 🪙', style: const TextStyle(fontSize: 16)))),
        TextButton(onPressed: () { Navigator.pop(c); Navigator.pushReplacement(c, MaterialPageRoute(builder: (_) => ChatScreen(ch: ch))); }, child: const Text('Chat to level up 💗')),
      ])));

  Widget scenarioRow(BuildContext context) {
    final list = scenariosFor(ch);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 18),
      const Text('🎬 Start a scenario', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
      const SizedBox(height: 4),
      const Text('Jump straight into a story with a ready-made scene.', style: TextStyle(color: Colors.white54, fontSize: 12)),
      const SizedBox(height: 10),
      SizedBox(height: 96, child: ListView.separated(
        scrollDirection: Axis.horizontal, itemCount: list.length, separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (c, i) => GestureDetector(
          onTap: () { Log.e('scenario'); Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => ChatScreen(ch: ch, scene: list[i][2], opening: list[i][3]))); },
          child: Container(width: 150, padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: const Color(0xFF161432), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFF4B3FA6))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(list[i][1], style: const TextStyle(fontSize: 26)), const SizedBox(height: 6),
              Text(list[i][0], maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
            ]))),
      )),
    ]);
  }

  Widget gallery(BuildContext context) => StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: fs.collection('users').doc(uid).collection('chats').doc(ch.id).snapshots(),
        builder: (c, cs) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: fs.collection('users').doc(uid).collection('unlocks').snapshots(),
          builder: (c, us) {
            final lvl = ((((cs.data?.data()?['xp']) ?? 0) as num).toInt()) ~/ 15 + 1;
            final owned = <String>{...?us.data?.docs.map((d) => d.id)};
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SizedBox(height: 18),
              Row(children: [const Text('Gallery', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)), const Spacer(), Text('💗 Your love level: $lvl', style: const TextStyle(color: _pink, fontSize: 12))]),
              const SizedBox(height: 8),
              SizedBox(height: 210, child: ListView.separated(
                scrollDirection: Axis.horizontal, itemCount: ch.gallery, separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (c, k) {
                  final i = k + 1, need = unlockLevels[k];
                  final open = owned.contains('${ch.id}_$i') || lvl >= need;
                  final url = ch.galleryImage(i);
                  final img = CachedNetworkImage(imageUrl: url, fit: BoxFit.cover, width: 140, height: 210,
                      placeholder: (_, __) => Container(width: 140, height: 210, color: const Color(0xFF1B1840)),
                      errorWidget: (_, __, ___) => Container(width: 140, height: 210, color: const Color(0xFF1B1840), child: const Icon(Icons.image_not_supported, color: Colors.white24)));
                  return GestureDetector(
                    onTap: () => open ? view(context, url) : lockedSheet(context, i, need),
                    child: ClipRRect(borderRadius: BorderRadius.circular(18), child: SizedBox(width: 140, height: 210, child: Stack(fit: StackFit.expand, children: [
                      open ? img : ImageFiltered(imageFilter: ImageFilter.blur(sigmaX: 22, sigmaY: 22), child: img),
                      if (!open) Container(color: Colors.black38, child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        const Icon(Icons.lock, size: 34), const SizedBox(height: 6),
                        Text('Lv $need or $unlockCost 🪙', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                      ])),
                    ]))),
                  );
                },
              )),
            ]);
          }),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Stack(children: [
          CustomScrollView(slivers: [
            SliverAppBar(
              expandedHeight: 460, pinned: true, backgroundColor: const Color(0xFF060521),
              actions: [IconButton(icon: const Icon(Icons.auto_fix_high), tooltip: 'Remix this character', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CreateScreen(remix: ch)))),
                IconButton(icon: const Icon(Icons.ios_share), onPressed: () { Log.e('share'); Share.share('Chat with ${ch.name} on $appName 💋 $siteUrl'); }),
                StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream: fs.collection('users').doc(uid).collection('favs').doc(ch.id).snapshots(),
                builder: (c, s) {
                  final fav = s.data?.exists == true;
                  return IconButton(icon: Icon(fav ? Icons.favorite : Icons.favorite_border, color: fav ? _pink : Colors.white), onPressed: () => _fav(ch.id, fav));
                })],
              flexibleSpace: FlexibleSpaceBar(background: Stack(fit: StackFit.expand, children: [
                TweenAnimationBuilder<double>(tween: Tween(begin: 1.0, end: 1.15), duration: const Duration(seconds: 14), builder: (c, v, w) => Transform.scale(scale: v, child: w), child: CharImg(ch)),
                const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.center, end: Alignment.bottomCenter, colors: [Colors.transparent, Color(0xFF060521)]))),
              ])),
            ),
            SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 120), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Expanded(child: Text('${ch.name}, ${ch.age}', style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900))), if (ch.nsfw) const Text('🔥 18+')]),
              const SizedBox(height: 4),
              Text(ch.tagline, style: const TextStyle(color: Colors.white70, fontSize: 16)),
              const SizedBox(height: 12),
              Wrap(spacing: 8, children: [for (final t in ch.tags) Chip(label: Text(t), backgroundColor: Colors.white10)]),
              if (ch.gallery > 0) gallery(context),
              scenarioRow(context),
              const SizedBox(height: 16),
              const Text('About', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              const SizedBox(height: 6),
              Text(ch.persona, style: const TextStyle(color: Colors.white70, height: 1.5)),
              const SizedBox(height: 16),
              const Text('First message', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              const SizedBox(height: 6),
              Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: const Color(0xFF161432), borderRadius: BorderRadius.circular(16)), child: Text(ch.greeting)),
            ]))),
          ]),
          Positioned(left: 20, right: 20, bottom: 24, child: SafeArea(child: Container(
            height: 58, decoration: BoxDecoration(borderRadius: BorderRadius.circular(30), gradient: const LinearGradient(colors: [_pink, _violet]),
                boxShadow: const [BoxShadow(color: Color(0x88FF3FA4), blurRadius: 20)]),
            child: TextButton.icon(
              onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => ChatScreen(ch: ch))),
              icon: const Icon(Icons.chat_bubble, color: Colors.white),
              label: const Text('Start chatting', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)))))),
        ]),
      );
}
