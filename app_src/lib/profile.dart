import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'applock.dart';
import 'config.dart';
import 'daily.dart';
import 'me_screens.dart';
import 'quests.dart';
import 'store.dart';
import 'theme.dart';
import 'util.dart';

Future<void> showPersonaEditor(BuildContext context, Map<String, dynamic> d) async {
  final n = TextEditingController(text: (d['pname'] ?? '').toString()), a = TextEditingController(text: (d['pdesc'] ?? '').toString());
  final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
    title: const Text('Your persona'),
    content: Column(mainAxisSize: MainAxisSize.min, children: [
      const Text('Characters will call you by this name and know this about you.', style: TextStyle(fontSize: 13)),
      TextField(controller: n, maxLength: 40, decoration: const InputDecoration(labelText: 'Your name')),
      TextField(controller: a, maxLength: 300, maxLines: 3, decoration: const InputDecoration(labelText: 'About you (age 18+, looks, likes…)')),
    ]),
    actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save'))]));
  if (ok == true) {
    try { await fs.collection('users').doc(uid).update({'pname': n.text.trim(), 'pdesc': a.text.trim()}); } catch (_) {}
  }
}

class Profile extends StatefulWidget {
  const Profile({super.key});
  @override State<Profile> createState() => _ProfileS();
}

class _ProfileS extends State<Profile> {
  String lang = 'English';
  int myChars = 0;
  static const langs = ['English', 'Banglish', 'বাংলা (Bangla)', 'हिन्दी (Hindi)', 'Español', 'Français', 'العربية (Arabic)', 'Português', 'Bahasa Indonesia'];

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) { if (mounted) setState(() => lang = p.getString('lang') ?? 'English'); });
    fs.collection('characters').where('owner', isEqualTo: uid).count().get().then((r) { if (mounted) setState(() => myChars = r.count ?? 0); }).catchError((_) {});
  }

  Future<void> claimRefs() async {
    int ok = 0, total = 0;
    try {
      final q = await fs.collection('referrals').where('referrer', isEqualTo: uid).get();
      total = q.docs.length;
      for (final d in q.docs) {
        final ex = await fs.collection('claims').doc(d.id).get();
        if (ex.exists) continue;
        try {
          final b = fs.batch();
          b.set(fs.collection('claims').doc(d.id), {'referrer': uid, 't': FieldValue.serverTimestamp()});
          b.update(fs.collection('users').doc(uid), {'coins': FieldValue.increment(20), 'claimRef': d.id});
          await b.commit();
          ok++;
        } catch (_) {}
      }
    } catch (_) {}
    Log.e('claim_ref', {'ok': ok});
    if (mounted) snack(context, ok > 0 ? '+${ok * 20} coins from $ok friend(s)! 🎉' : '$total joined. Rewards unlock after a friend sends 5 messages.');
  }

  void inviteSheet(Map<String, dynamic> d) => showModalBottomSheet(context: context, backgroundColor: kCard, builder: (_) => SafeArea(child: Padding(padding: const EdgeInsets.all(20), child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('Invite friends, earn 20 🪙 each', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        const SizedBox(height: 6),
        const Text('A referral counts once your friend signs up with a Google account and sends 5 messages. Unlimited!', textAlign: TextAlign.center, style: TextStyle(color: kLav)),
        const SizedBox(height: 14),
        SelectableText('${d['ref'] ?? ''}', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: 3)),
        const SizedBox(height: 14),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          FilledButton.icon(onPressed: () { Log.e('share'); Share.share('Meet your AI companions on $appName 💋 Download: $siteUrl  Use my code ${d['ref']} for a bonus!'); }, icon: const Icon(Icons.share), label: const Text('Share')),
          const SizedBox(width: 10),
          OutlinedButton(onPressed: () { Navigator.pop(context); claimRefs(); }, child: const Text('Claim rewards')),
        ]),
      ]))));

  void settingsSheet() => showModalBottomSheet(context: context, backgroundColor: kCard, builder: (_) => StatefulBuilder(builder: (c, set) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(leading: const Icon(Icons.language), title: const Text('Chat language'), trailing: DropdownButton<String>(
          value: langs.contains(lang) ? lang : 'English', underline: const SizedBox(), dropdownColor: kCard2,
          items: [for (final l in langs) DropdownMenuItem(value: l, child: Text(l))],
          onChanged: (v) async { if (v == null) return; set(() => lang = v); setState(() {}); (await SharedPreferences.getInstance()).setString('lang', v); })),
        ListTile(leading: const Icon(Icons.lock_outline), title: const Text('App lock (PIN)'), onTap: () { Navigator.pop(context); pinSettings(context); }),
        ListTile(leading: const Icon(Icons.privacy_tip_outlined), title: const Text('Privacy Policy'), onTap: () => openUrl('$siteUrl/privacy')),
        ListTile(leading: const Icon(Icons.description_outlined), title: const Text('Terms'), onTap: () => openUrl('$siteUrl/terms')),
        ListTile(leading: const Icon(Icons.delete_outline), title: const Text('Delete all my chats'), onTap: () { Navigator.pop(context); wipe(); }),
        ListTile(leading: const Icon(Icons.logout), title: const Text('Sign out'), onTap: () { Navigator.pop(context); FirebaseAuth.instance.signOut(); }),
      ]))));

  Future<void> wipe() async {
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: const Text('Delete all my chats?'),
      content: const Text('Every conversation and love level will be erased permanently.'),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete everything'))]));
    if (ok != true) return;
    try {
      final q = await fs.collection('users').doc(uid).collection('chats').get();
      final b = fs.batch();
      for (final d in q.docs) { b.delete(d.reference); }
      await b.commit();
      if (mounted) snack(context, 'All chats deleted.');
    } catch (e) { if (mounted) snack(context, 'Failed: $e'); }
  }

  List<List<Object>> achievements(Map<String, dynamic> d) {
    final msgs = ((d['msgCount'] ?? 0) as num).toInt(), streak = ((d['streak'] ?? 0) as num).toInt(), coins = ((d['coins'] ?? 0) as num).toInt();
    return [
      ['💬', 'First words', msgs >= 1], ['🗣', 'Chatterbox · 50 msgs', msgs >= 50], ['💞', 'Devoted · 300 msgs', msgs >= 300],
      ['🔥', '3-day streak', streak >= 3], ['🏆', '7-day streak', streak >= 7], ['👑', '30-day streak', streak >= 30], ['🪙', 'Collector · 100 coins', coins >= 100],
    ];
  }

  void pickBadge(Map<String, dynamic> d) => showModalBottomSheet(context: context, backgroundColor: kCard, builder: (_) => SafeArea(child: Padding(padding: const EdgeInsets.all(18), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Pick a badge', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final a in achievements(d)) Opacity(opacity: a[2] == true ? 1 : 0.35, child: GestureDetector(
          onTap: a[2] == true ? () async { Navigator.pop(context); try { await fs.collection('users').doc(uid).update({'badge': a[0]}); } catch (_) {} } : null,
          child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), decoration: BoxDecoration(color: kCard2, borderRadius: BorderRadius.circular(20), border: Border.all(color: a[2] == true ? kPink : kBorder)),
            child: Text('${a[0]} ${a[1]}'))))]),
        const SizedBox(height: 8),
        const Text('Greyed-out badges are still locked. Keep chatting and keep your streak!', style: TextStyle(color: kLav, fontSize: 12)),
      ]))));

  Widget stat(String label, Object v) => Expanded(child: Column(children: [
        Text('$v', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)), Text(label, style: const TextStyle(fontSize: 12, color: kLav))]));

  Widget quick(IconData i, String t, VoidCallback f, {bool dot = false}) => Expanded(child: InkWell(onTap: f, child: Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: Column(children: [
        Stack(clipBehavior: Clip.none, children: [Icon(i, color: kLav, size: 28), if (dot) Positioned(top: -2, right: -4, child: Container(width: 9, height: 9, decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle)))]),
        const SizedBox(height: 6), Text(t, style: const TextStyle(color: kLav, fontWeight: FontWeight.w700, fontSize: 13))]))));

  Widget row(IconData i, String t, VoidCallback f, {String? n}) => ListTile(leading: Icon(i, color: kLav), title: Text(t, style: const TextStyle(color: kLav, fontWeight: FontWeight.w700)),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [if (n != null) Text(n, style: const TextStyle(color: kLav)), const Icon(Icons.chevron_right, color: kLav)]), onTap: f);

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Map<String, dynamic>?>(
        valueListenable: UserStore.data,
        builder: (c, d, _) {
          if (d == null) return const Center(child: CircularProgressIndicator());
          final photo = FirebaseAuth.instance.currentUser?.photoURL;
          final msgs = ((d['msgCount'] ?? 0) as num).toInt(), streak = ((d['streak'] ?? 0) as num).toInt(), coins = ((d['coins'] ?? 0) as num).toInt();
          final name = (d['pname'] ?? '').toString().isNotEmpty ? d['pname'] : (d['name'] ?? 'You');
          return SafeArea(child: ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 24), children: [
            Row(children: [
              gradText('Profile', 30), const Spacer(),
              IconButton.filledTonal(style: IconButton.styleFrom(backgroundColor: kCard2), icon: const Icon(Icons.edit_outlined, size: 20), onPressed: () => showPersonaEditor(context, d)),
              IconButton.filledTonal(style: IconButton.styleFrom(backgroundColor: kCard2), icon: const Icon(Icons.settings_outlined, size: 20), onPressed: settingsSheet),
            ]),
            const SizedBox(height: 12),
            ClipRRect(borderRadius: BorderRadius.circular(18), child: Container(
              decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3A1760), kCard])),
              child: Column(children: [
                Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 12), child: Row(children: [
                  Container(padding: const EdgeInsets.all(3), decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [kPink, Color(0xFF29D3FF)]), boxShadow: [BoxShadow(color: Color(0x88FF3FA4), blurRadius: 18)]),
                    child: CircleAvatar(radius: 38, backgroundColor: kCard2, backgroundImage: photo != null ? NetworkImage(photo) : null, child: photo == null ? const Icon(Icons.person, size: 36) : null)),
                  const SizedBox(width: 16),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${d['badge'] ?? ''} $name'.trim(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    GestureDetector(onTap: () => pickBadge(d), child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(12), border: Border.all(color: kBorder)),
                      child: const Row(mainAxisSize: MainAxisSize.min, children: [Text('🏅 Pick a Badge', style: TextStyle(color: kLav, fontWeight: FontWeight.w700)), Icon(Icons.chevron_right, size: 18, color: kLav)]))),
                    const SizedBox(height: 8),
                    GestureDetector(onTap: () { Clipboard.setData(ClipboardData(text: '${d['ref']}')); snack(context, 'ID copied'); },
                      child: Text('ID: ${d['ref']}  ⧉', style: const TextStyle(color: kLav, fontSize: 13))),
                  ])),
                ])),
                Container(color: Colors.black26, padding: const EdgeInsets.symmetric(vertical: 12), child: Row(children: [stat('Messages', msgs), stat('Streak', streak), stat('Characters', myChars)])),
                InkWell(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StoreScreen())),
                  child: Container(color: const Color(0xFF3B1470), padding: const EdgeInsets.fromLTRB(16, 12, 16, 12), child: Row(children: [
                    const Text('Free Plan', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: kLav)), const Spacer(),
                    Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(color: const Color(0xFF5A2A9A), borderRadius: BorderRadius.circular(8)), child: Text('🪙 $coins', style: const TextStyle(fontWeight: FontWeight.w800))),
                    const SizedBox(width: 10), const Text('Details', style: TextStyle(color: kLav)), const Icon(Icons.chevron_right, color: kLav, size: 20)]))),
              ]))),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: _big(Icons.card_giftcard, 'Invite & Earn', () => inviteSheet(d))),
              const SizedBox(width: 12),
              Expanded(child: _big(Icons.storefront_outlined, 'Store', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StoreScreen())), tag: 'NEW')),
            ]),
            const SizedBox(height: 12),
            Container(decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(16)), child: Row(children: [
              quick(Icons.today_outlined, 'Daily', () => claimDaily(context, d), dot: dailyReady(d)),
              quick(Icons.emoji_events_outlined, 'Quests', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Scaffold(body: QuestsScreen()))), dot: questReady(d)),
              quick(Icons.folder_special_outlined, 'Favorites', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FavoritesScreen()))),
              quick(Icons.language, 'Language', settingsSheet),
            ])),
            const SizedBox(height: 12),
            Container(decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(16)), child: Column(children: [
              row(Icons.face_retouching_natural, 'My Characters', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MyCharsScreen())), n: '$myChars'),
              const Divider(height: 1, color: Colors.white10),
              row(Icons.menu_book_outlined, 'My Memories', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MemoriesScreen()))),
              const Divider(height: 1, color: Colors.white10),
              row(Icons.photo_library_outlined, 'My Photos', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MyPhotosScreen()))),
              const Divider(height: 1, color: Colors.white10),
              row(Icons.military_tech_outlined, 'Achievements', () => pickBadge(d)),
            ])),
          ]));
        },
      );

  Widget _big(IconData i, String t, VoidCallback f, {String? tag}) => Stack(clipBehavior: Clip.none, children: [
        InkWell(onTap: f, borderRadius: BorderRadius.circular(16), child: Container(height: 62, decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(16), border: Border.all(color: kBorder.withOpacity(0.4))),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(i, color: kLav), const SizedBox(width: 10), Text(t, style: const TextStyle(color: kLav, fontWeight: FontWeight.w800, fontSize: 16))]))),
        if (tag != null) Positioned(top: -6, right: 0, child: Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(4)), child: Text(tag, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900)))),
      ]);
}

class StoreScreen extends StatelessWidget {
  const StoreScreen({super.key});

  Future<void> buy(BuildContext c, Map p) async {
    final ctl = TextEditingController();
    final ref = await showDialog<String>(context: c, builder: (_) => AlertDialog(
      title: Text('${p['coins']} coins – ${p['price']}'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('Send the payment using the instructions on the previous screen, then paste your transaction ID / reference here.'),
        TextField(controller: ctl, decoration: const InputDecoration(labelText: 'Transaction ID / reference')),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, ctl.text.trim()), child: const Text('Submit'))],
    ));
    if (ref == null || ref.isEmpty) return;
    await fs.collection('orders').add({'uid': uid, 'email': FirebaseAuth.instance.currentUser?.email ?? '',
      'coins': p['coins'], 'price': p['price'], 'usd': p['usd'] ?? 0, 'txRef': ref, 'status': 'pending', 'createdAt': FieldValue.serverTimestamp()});
    Log.e('order', {'coins': p['coins']});
    if (c.mounted) snack(c, 'Order received! Coins are added after verification (usually within a few hours).');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Get coins 🪙')),
        body: FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          future: fs.collection('config').doc('store').get(),
          builder: (c, s) {
            if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            final d = s.data?.data();
            if (d == null) return const Center(child: Text('Store is not configured yet.'));
            final packs = (d['packs'] as List? ?? []).cast<Map>();
            return ListView(padding: const EdgeInsets.all(16), children: [
              Card(child: Padding(padding: const EdgeInsets.all(14), child: Text((d['info'] ?? '').toString()))),
              for (final p in packs)
                ListTile(leading: const Text('🪙', style: TextStyle(fontSize: 28)), title: Text('${p['coins']} coins'),
                    trailing: FilledButton(onPressed: () => buy(context, p), child: Text('${p['price']}'))),
              const Padding(padding: EdgeInsets.all(12), child: Text('Free ways: daily bonus and inviting friends.', style: TextStyle(color: Colors.white54))),
            ]);
          },
        ),
      );
}
