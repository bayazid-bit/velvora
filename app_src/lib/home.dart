import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'chat.dart';
import 'charpage.dart';
import 'characters.dart';
import 'daily.dart';
import 'store.dart';
import 'theme.dart';
import 'util.dart';

class HomeTab extends StatefulWidget {
  const HomeTab({super.key});
  @override State<HomeTab> createState() => _HT();
}

class _HT extends State<HomeTab> {
  int tab = 0, page = 0;
  String query = '', sort = 'Trending', gender = 'All';
  bool nsfwOn = true, showBanner = true;
  final tagsSel = <String>{};
  late Future<List<Char>> _f = publicChars();
  late Future<Map<String, dynamic>> _c = appCfg();
  static const allTags = ['Flirty', 'Romantic', 'Shy', 'Dominant', 'Fantasy', 'Roleplay', 'Anime', 'Gamer', 'Mentor', 'Friendly'];
  static const defBanners = [
    {'title': 'Invite friends, earn 20 🪙 each', 'text': 'Unlimited referrals. Share your code from Rewards.', 'color': 0xFFFF3FA4},
    {'title': '🔥 Keep your daily streak', 'text': 'A bigger bonus every day you come back.', 'color': 0xFF8E2DE2},
    {'title': '🎭 Create your dream companion', 'text': 'Write it with AI in seconds.', 'color': 0xFF3F51B5},
  ];
  static const defEvents = [
    {'emoji': '💝', 'title': 'Invite & Earn', 'text': 'Every friend who sends 5 messages gives you 20 coins.'},
    {'emoji': '🔥', 'title': 'Streak bonus', 'text': 'Check in daily: the bonus grows up to 10 coins.'},
    {'emoji': '🎁', 'title': 'Send gifts', 'text': 'Gifts give your favourite character extra love XP.'},
  ];

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) { if (mounted) setState(() => nsfwOn = p.getBool('nsfw') ?? true); });
  }

  bool ok(Char x) {
    if (!nsfwOn && x.nsfw) return false;
    if (gender != 'All' && x.gender != gender && x.gender != 'Any') return false;
    if (tagsSel.isNotEmpty && !x.tags.any(tagsSel.contains)) return false;
    if (query.isNotEmpty && !'${x.name} ${x.tagline} ${x.tags.join(' ')}'.toLowerCase().contains(query)) return false;
    return true;
  }

  void open(Char x) {
    Log.e('open_char', {'id': x.id});
    Navigator.push(context, MaterialPageRoute(builder: (_) => CharPage(ch: x)));
  }

  Widget filterPill(String label, {IconData icon = Icons.keyboard_arrow_down, bool pink = false}) => Container(
        height: 40, padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(color: pink ? const Color(0x33FF3FA4) : null, borderRadius: BorderRadius.circular(14), border: Border.all(color: pink ? kPink : kBorder, width: 1.5)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [Flexible(child: Text(label, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, color: pink ? kPink : Colors.white))), const SizedBox(width: 4), Icon(icon, size: 20, color: pink ? kPink : Colors.white)]),
      );

  void pickTags() => showModalBottomSheet(context: context, backgroundColor: kCard, builder: (_) => StatefulBuilder(builder: (c, set) => SafeArea(child: Padding(
        padding: const EdgeInsets.all(18), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [const Text('Filter by tags', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)), const Spacer(),
            TextButton(onPressed: () { set(() => tagsSel.clear()); setState(() {}); }, child: const Text('Clear'))]),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [for (final t in allTags) FilterChip(label: Text(t), selected: tagsSel.contains(t), selectedColor: kPink,
              onSelected: (v) { set(() => v ? tagsSel.add(t) : tagsSel.remove(t)); setState(() {}); })]),
        ])))));

  Widget banners(Map<String, dynamic>? cfg) {
    final list = ((cfg?['banners'] as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final items = list.isEmpty ? defBanners.map((e) => Map<String, dynamic>.from(e)).toList() : list;
    items.insert(0, {'cod': true});
    if (!showBanner) return const SizedBox();
    return Column(children: [
      SizedBox(height: 140, child: Stack(children: [
        PageView.builder(itemCount: items.length, onPageChanged: (i) => setState(() => page = i), itemBuilder: (c, i) {
          final b = items[i];
          if (b['cod'] == true) return codCard();
          final col = Color(((b['color'] ?? 0xFFFF3FA4) as num).toInt());
          return Container(
            margin: const EdgeInsets.symmetric(horizontal: 2), padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: kBorder),
                gradient: LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, colors: [col, col.withOpacity(0.25), kBg])),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text((b['title'] ?? '').toString(), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, height: 1.15)),
              const SizedBox(height: 6),
              Text((b['text'] ?? '').toString(), style: const TextStyle(color: Colors.white70)),
            ]));
        }),
        Positioned(top: 6, right: 8, child: InkWell(onTap: () => setState(() => showBanner = false), child: const Icon(Icons.close, size: 22))),
      ])),
      Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (int i = 0; i < items.length; i++) Container(margin: const EdgeInsets.symmetric(horizontal: 3), width: 6, height: 6, decoration: BoxDecoration(shape: BoxShape.circle, color: i == page ? Colors.white : Colors.white24)),
      ])),
    ]);
  }

  Widget codCard() {
    final x = builtIns[DateTime.now().difference(DateTime(2024)).inDays % builtIns.length];
    return GestureDetector(
      onTap: () => open(x),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 2), decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: kBorder)),
        child: ClipRRect(borderRadius: BorderRadius.circular(16), child: Stack(fit: StackFit.expand, children: [
          CharImg(x),
          const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.centerRight, end: Alignment.centerLeft, colors: [Colors.transparent, Color(0xE6060521)]))),
          Positioned(left: 16, bottom: 14, right: 90, child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            pill('✨ Character of the day', filled: true, color: kPink), const SizedBox(height: 6),
            Text(x.name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
            Text(x.tagline, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
          ])),
        ])),
      ),
    );
  }

  Widget continueRow() => ValueListenableBuilder<List<Char>>(
        valueListenable: RecentStore.list,
        builder: (c, l, _) {
          if (l.isEmpty) return const SizedBox();
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Padding(padding: EdgeInsets.only(top: 6, bottom: 8), child: Text('Continue chatting', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
            SizedBox(height: 92, child: ListView(scrollDirection: Axis.horizontal, children: [for (final ch in l) GestureDetector(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(ch: ch))),
              child: Padding(padding: const EdgeInsets.only(right: 14), child: Column(children: [
                Container(padding: const EdgeInsets.all(2.5), decoration: const BoxDecoration(shape: BoxShape.circle, gradient: kGrad),
                    child: CircleAvatar(radius: 28, backgroundColor: ch.c, child: ClipOval(child: SizedBox(width: 56, height: 56, child: CharImg(ch))))),
                const SizedBox(height: 4),
                SizedBox(width: 64, child: Text(ch.name, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600))),
              ])))])),
            const SizedBox(height: 6),
          ]);
        });

  Widget card(Char x, bool fav, int i) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1), duration: Duration(milliseconds: 300 + (i % 8) * 60),
        builder: (c, v, child) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, (1 - v) * 22), child: child)),
        child: GestureDetector(
          onTap: () => open(x),
          child: Container(
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), border: Border.all(color: kBorder, width: 1.5)),
            child: ClipRRect(borderRadius: BorderRadius.circular(18), child: Stack(fit: StackFit.expand, children: [
              CharImg(x),
              const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.center, end: Alignment.bottomCenter, colors: [Colors.transparent, Color(0xF2000000)]))),
              Positioned(top: 2, right: 0, child: PopupMenuButton<String>(
                icon: Container(padding: const EdgeInsets.symmetric(horizontal: 6), decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.more_horiz, size: 20)),
                color: kCard2,
                onSelected: (v) { if (v == 'fav') toggleFav(x.id, fav); if (v == 'rep') { Log.e('report', {'char': x.id}); snack(context, 'Thanks, we will review it.'); } },
                itemBuilder: (_) => [PopupMenuItem(value: 'fav', child: Text(fav ? '💔 Remove favorite' : '❤ Add to favorites')), const PopupMenuItem(value: 'rep', child: Text('🚩 Report'))])),
              if (fav) const Positioned(top: 10, left: 10, child: Icon(Icons.favorite, color: kPink, size: 18)),
              Positioned(left: 10, right: 10, bottom: 10, child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(x.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                const SizedBox(height: 2),
                Text(x.tagline, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Colors.white70)),
                const SizedBox(height: 6),
                SingleChildScrollView(scrollDirection: Axis.horizontal, physics: const NeverScrollableScrollPhysics(), child: Row(children: [
                  if (x.nsfw) pill('18+', filled: true),
                  for (final t in x.tags.take(2)) pill(t),
                ])),
                const SizedBox(height: 6),
                Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(10)),
                    child: Text(x.creator, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis)),
              ])),
            ])),
          ),
        ),
      );

  Widget characters() => FutureBuilder<List<Char>>(
        future: _f,
        builder: (c, s) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: fs.collection('users').doc(uid).collection('favs').snapshots(),
          builder: (c, f) {
            final favs = <String>{...?f.data?.docs.map((d) => d.id)};
            final all = <Char>[...builtIns, ...?s.data];
            final list = all.where(ok).toList();
            final idx = {for (int i = 0; i < list.length; i++) list[i]: i};
            list.sort((a, b) {
              int k = 0;
              if (sort == 'A–Z') { k = a.name.compareTo(b.name); }
              else if (sort == 'Community') { k = (a.builtIn ? 1 : 0) - (b.builtIn ? 1 : 0); }
              else { k = (b.featured ? 1 : 0) - (a.featured ? 1 : 0); }
              return k != 0 ? k : idx[a]!.compareTo(idx[b]!);
            });
            return RefreshIndicator(
              onRefresh: () async { _f = publicChars(force: true); await _f; if (mounted) setState(() {}); },
              child: CustomScrollView(slivers: [
                SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(14, 6, 14, 0), child: Column(children: [
                  FutureBuilder<Map<String, dynamic>>(future: _c, builder: (c, a) => banners(a.data)),
                  FutureBuilder<Map<String, dynamic>>(future: _c, builder: (c, a) {
                    final t = (a.data?['announce'] ?? '').toString();
                    return t.isEmpty ? const SizedBox() : Container(width: double.infinity, margin: const EdgeInsets.only(bottom: 6), padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), color: kCard, border: Border.all(color: kBorder)), child: Text('📣 $t'));
                  }),
                  const DailyBanner(),
                  continueRow(),
                  Row(children: [
                    PopupMenuButton<String>(color: kCard2, onSelected: (v) => setState(() => sort = v), child: filterPill(sort),
                        itemBuilder: (_) => [for (final o in ['Trending', 'Community', 'A–Z']) PopupMenuItem(value: o, child: Text(o))]),
                    const SizedBox(width: 8),
                    PopupMenuButton<String>(color: kCard2, onSelected: (v) => setState(() => gender = v), child: filterPill(gender),
                        itemBuilder: (_) => [for (final o in ['All', 'Female', 'Male', 'Non-binary']) PopupMenuItem(value: o, child: Text(o))]),
                    const SizedBox(width: 8),
                    Expanded(child: GestureDetector(onTap: pickTags, child: filterPill(tagsSel.isEmpty ? 'All tags' : '${tagsSel.length} tags', icon: Icons.filter_alt, pink: true))),
                  ]),
                  const SizedBox(height: 10),
                ]))),
                if (list.isEmpty) const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(40), child: Center(child: Text('No characters match these filters.', style: TextStyle(color: kLav))))),
                SliverPadding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 20), sliver: SliverGrid.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 0.7),
                  itemCount: list.length, itemBuilder: (c, i) => card(list[i], favs.contains(list[i].id), i))),
              ]),
            );
          },
        ),
      );

  Widget events() => FutureBuilder<Map<String, dynamic>>(future: _c, builder: (c, a) {
        final list = ((a.data?['events'] as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        final items = list.isEmpty ? defEvents.map((e) => Map<String, dynamic>.from(e)).toList() : list;
        return ListView(padding: const EdgeInsets.all(14), children: [for (final e in items) Container(
          margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(18), border: Border.all(color: kBorder.withOpacity(0.6))),
          child: Row(children: [Text((e['emoji'] ?? '🎉').toString(), style: const TextStyle(fontSize: 34)), const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text((e['title'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              const SizedBox(height: 4), Text((e['text'] ?? '').toString(), style: const TextStyle(color: kLav))]))]))]);
      });

  Widget photos() => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: fs.collection('users').doc(uid).collection('unlocks').snapshots(),
        builder: (c, u) {
          final tiles = <List<Object>>[for (final ch in builtIns) [ch, ch.image]];
          for (final d in (u.data?.docs ?? [])) {
            final m = RegExp(r'^(.*)_(\d)$').firstMatch(d.id);
            if (m == null) continue;
            final ch = builtIns.where((x) => x.id == m.group(1)).toList();
            if (ch.isNotEmpty) tiles.add([ch.first, ch.first.galleryImage(int.parse(m.group(2)!))]);
          }
          return GridView.builder(
            padding: const EdgeInsets.all(12), itemCount: tiles.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 0.72),
            itemBuilder: (c, i) => GestureDetector(onTap: () => open(tiles[i][0] as Char),
              child: Container(decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: kBorder)),
                child: ClipRRect(borderRadius: BorderRadius.circular(14), child: Stack(fit: StackFit.expand, children: [
                  CachedNetworkImage(imageUrl: tiles[i][1] as String, fit: BoxFit.cover, errorWidget: (_, __, ___) => Container(color: kCard2), placeholder: (_, __) => Container(color: kCard2)),
                  Positioned(left: 8, bottom: 8, child: pill((tiles[i][0] as Char).name, filled: true, color: Colors.black54)),
                ])))),
          );
        },
      );

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(14, 10, 14, 4), child: Row(children: [
          Expanded(child: SizedBox(height: 46, child: TextField(
            onChanged: (v) => setState(() => query = v.trim().toLowerCase()),
            decoration: InputDecoration(hintText: 'Search', hintStyle: const TextStyle(color: kLav), prefixIcon: const Icon(Icons.search, color: kLav), contentPadding: EdgeInsets.zero,
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kBorder, width: 1.5)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kPink, width: 1.5)))))),
          const SizedBox(width: 10),
          const Text('NSFW', style: TextStyle(color: kLav, fontWeight: FontWeight.w800, fontSize: 12)),
          Switch(value: nsfwOn, activeColor: Colors.white, activeTrackColor: kPink, onChanged: (v) async { setState(() => nsfwOn = v); (await SharedPreferences.getInstance()).setBool('nsfw', v); }),
          Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(shape: BoxShape.rectangle, borderRadius: BorderRadius.circular(14), border: Border.all(color: kLav, width: 1.5)),
              child: const Text('18+', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12))),
        ])),
        Padding(padding: const EdgeInsets.fromLTRB(14, 6, 14, 6), child: Row(children: [
          for (final t in [['Characters', ''], ['Events', 'HOT'], ['Photos', '']].asMap().entries) GestureDetector(
            onTap: () => setState(() => tab = t.key),
            child: Padding(padding: const EdgeInsets.only(right: 22), child: Stack(clipBehavior: Clip.none, children: [
              Container(padding: const EdgeInsets.only(bottom: 6), decoration: BoxDecoration(border: Border(bottom: BorderSide(color: tab == t.key ? kPink : Colors.transparent, width: 2.5))),
                  child: Text(t.value[0], style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: tab == t.key ? kPink : kLav.withOpacity(0.7)))),
              if (t.value[1].isNotEmpty) Positioned(top: -10, right: -22, child: Container(padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1), decoration: BoxDecoration(color: const Color(0xFFFF8A00), borderRadius: BorderRadius.circular(4)), child: Text(t.value[1], style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w900)))),
            ]))),
        ])),
        Expanded(child: [characters(), events(), photos()][tab]),
      ]);
}

Future<void> toggleFav(String id, bool fav) async {
  final r = fs.collection('users').doc(uid).collection('favs').doc(id);
  try { fav ? await r.delete() : await r.set({'t': FieldValue.serverTimestamp()}); } catch (_) {}
}
