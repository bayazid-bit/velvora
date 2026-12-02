import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'charpage.dart';
import 'characters.dart';
import 'chat.dart';
import 'store.dart';
import 'theme.dart';
import 'util.dart';

class MyCharsScreen extends StatefulWidget {
  const MyCharsScreen({super.key});
  @override State<MyCharsScreen> createState() => _MCS();
}

class _MCS extends State<MyCharsScreen> {
  late Future<QuerySnapshot<Map<String, dynamic>>> f = fs.collection('characters').where('owner', isEqualTo: uid).get();
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('My Characters')),
        body: FutureBuilder<QuerySnapshot<Map<String, dynamic>>>(future: f, builder: (c, s) {
          if (!s.hasData) return const Center(child: CircularProgressIndicator());
          final docs = s.data!.docs;
          if (docs.isEmpty) return const Center(child: Text('You have not created a character yet.\nTap the + button to make one ✨', textAlign: TextAlign.center, style: TextStyle(color: kLav)));
          return ListView(children: [for (final d in docs) ListTile(
            leading: CircleAvatar(radius: 26, backgroundColor: kCard2, child: ClipOval(child: SizedBox(width: 52, height: 52, child: CharImg(Char.fromMap(d.id, d.data()))))),
            title: Text(d.data()['name'] ?? ''), subtitle: Text(d.data()['needsReview'] == true ? '🕒 Waiting for review (private until approved)' : d.data()['public'] == true ? 'Public' : 'Hidden / private', style: const TextStyle(color: kLav)),
            trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () async {
              try { await d.reference.delete(); invalidatePublicChars(); setState(() { f = fs.collection('characters').where('owner', isEqualTo: uid).get(); }); } catch (_) {}
            }),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CharPage(ch: Char.fromMap(d.id, d.data())))))]);
        }),
      );
}

class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Favorites')),
        body: FutureBuilder<List<Char>>(future: publicChars(), builder: (c, pc) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: fs.collection('users').doc(uid).collection('favs').snapshots(),
          builder: (c, s) {
            final ids = <String>{...?s.data?.docs.map((d) => d.id)};
            final list = [...builtIns, ...?pc.data].where((x) => ids.contains(x.id)).toList();
            if (list.isEmpty) return const Center(child: Text('No favorites yet.\nTap the ⋯ on a character card ❤', textAlign: TextAlign.center, style: TextStyle(color: kLav)));
            return GridView.builder(padding: const EdgeInsets.all(12), itemCount: list.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 0.75),
              itemBuilder: (c, i) => GestureDetector(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CharPage(ch: list[i]))),
                child: Container(decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: kBorder)),
                  child: ClipRRect(borderRadius: BorderRadius.circular(14), child: Stack(fit: StackFit.expand, children: [CharImg(list[i]),
                    Positioned(left: 8, bottom: 8, child: pill(list[i].name, filled: true, color: Colors.black54))])))));
          },
        )),
      );
}

class MemoriesScreen extends StatelessWidget {
  const MemoriesScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('My Memories')),
        body: FutureBuilder<QuerySnapshot<Map<String, dynamic>>>(future: fs.collection('users').doc(uid).collection('chats').get(), builder: (c, s) {
          if (!s.hasData) return const Center(child: CircularProgressIndicator());
          final docs = s.data!.docs.where((d) => (d.data()['pins'] ?? '').toString().isNotEmpty).toList();
          if (docs.isEmpty) return const Center(child: Padding(padding: EdgeInsets.all(30), child: Text('No memories yet.\nIn any chat open ⋮ then 🧠 Memory to pin facts your character should never forget.', textAlign: TextAlign.center, style: TextStyle(color: kLav))));
          return ListView(padding: const EdgeInsets.all(14), children: [for (final d in docs) GestureDetector(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(ch: Char.fromMap(d.id, d.data())))),
            child: Container(margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(16)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${d.data()['emoji'] ?? ''} ${d.data()['name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 6), Text(d.data()['pins'].toString(), style: const TextStyle(color: kLav))])))]);
        }),
      );
}

class MyPhotosScreen extends StatelessWidget {
  const MyPhotosScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('My Photos')),
        body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(stream: fs.collection('users').doc(uid).collection('unlocks').snapshots(), builder: (c, s) {
          final tiles = <List<Object>>[];
          for (final d in (s.data?.docs ?? [])) {
            final m = RegExp(r'^(.*)_(\d)$').firstMatch(d.id);
            if (m == null) continue;
            final ch = builtIns.where((x) => x.id == m.group(1)).toList();
            if (ch.isNotEmpty) tiles.add([ch.first, ch.first.galleryImage(int.parse(m.group(2)!))]);
          }
          if (tiles.isEmpty) return const Center(child: Padding(padding: EdgeInsets.all(30), child: Text('No unlocked photos yet.\nOpen a character and tap a locked gallery photo 🔓', textAlign: TextAlign.center, style: TextStyle(color: kLav))));
          return GridView.builder(padding: const EdgeInsets.all(12), itemCount: tiles.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 0.72),
            itemBuilder: (c, i) => GestureDetector(
              onTap: () => showDialog(context: context, builder: (_) => Dialog(backgroundColor: Colors.black, insetPadding: EdgeInsets.zero, child: InteractiveViewer(child: CachedNetworkImage(imageUrl: tiles[i][1] as String, fit: BoxFit.contain)))),
              child: ClipRRect(borderRadius: BorderRadius.circular(14), child: CachedNetworkImage(imageUrl: tiles[i][1] as String, fit: BoxFit.cover, errorWidget: (_, __, ___) => Container(color: kCard2)))));
        }),
      );
}
