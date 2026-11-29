import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'config.dart';
import 'store.dart';
import 'util.dart';

class Profile extends StatefulWidget {
  const Profile({super.key});
  @override State<Profile> createState() => _ProfileS();
}

class _ProfileS extends State<Profile> {
  String lang = 'English';
  static const langs = ['English', 'Banglish', 'বাংলা (Bangla)', 'हिन्दी (Hindi)', 'Español', 'Français', 'العربية (Arabic)', 'Português', 'Bahasa Indonesia'];

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) { if (mounted) setState(() => lang = p.getString('lang') ?? 'English'); });
  }

  Future<void> daily(Map<String, dynamic> d) async {
    final last = (d['lastDaily'] as Timestamp?)?.toDate();
    int streak = ((d['streak'] ?? 0) as num).toInt();
    if (last != null) {
      final h = DateTime.now().difference(last).inHours;
      if (h < 20) { snack(context, 'Come back in about ${20 - h}h for your next bonus'); return; }
      streak = h <= 48 ? streak + 1 : 1;
    } else { streak = 1; }
    final bonus = 5 + (streak - 1).clamp(0, 5).toInt();
    try {
      await fs.collection('users').doc(uid).update({'coins': FieldValue.increment(bonus), 'lastDaily': FieldValue.serverTimestamp(), 'streak': streak});
      Log.e('daily', {'streak': streak});
      if (mounted) snack(context, '🔥 Day $streak streak! +$bonus coins');
    } catch (_) { if (mounted) snack(context, 'Try again in a bit'); }
  }

  Future<void> claim() async {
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

  Future<void> editPersona(Map<String, dynamic> d) async {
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

  Widget badge(String e, String t, bool on) => Opacity(opacity: on ? 1 : 0.35, child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: on ? const Color(0x33FF2D75) : Colors.white10, borderRadius: BorderRadius.circular(20), border: on ? Border.all(color: const Color(0xFFFF2D75)) : null),
        child: Text('$e $t', style: const TextStyle(fontSize: 12))));

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Map<String, dynamic>?>(
        valueListenable: UserStore.data,
        builder: (c, d, _) {
          if (d == null) return const Center(child: CircularProgressIndicator());
          final code = d['ref'] ?? '';
          final photo = FirebaseAuth.instance.currentUser?.photoURL;
          final msgs = ((d['msgCount'] ?? 0) as num).toInt(), streak = ((d['streak'] ?? 0) as num).toInt(), coins = ((d['coins'] ?? 0) as num).toInt();
          return ListView(padding: const EdgeInsets.all(16), children: [
            Row(children: [
              CircleAvatar(radius: 30, backgroundImage: photo != null ? NetworkImage(photo) : null, child: photo == null ? const Icon(Icons.person) : null),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text((d['pname'] ?? '').toString().isNotEmpty ? d['pname'] : (d['name'] ?? 'You'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                Text(d['email'] ?? '', style: const TextStyle(color: Colors.white54, fontSize: 12)),
              ])),
              IconButton(icon: const Icon(Icons.edit), onPressed: () => editPersona(d)),
            ]),
            const SizedBox(height: 16),
            Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(borderRadius: BorderRadius.circular(24),
                gradient: const LinearGradient(colors: [Color(0xFFFF2D75), Color(0xFF8E2DE2)]), boxShadow: const [BoxShadow(color: Color(0x55FF2D75), blurRadius: 20)]),
              child: Column(children: [
                Text('🪙 $coins', style: const TextStyle(fontSize: 42, fontWeight: FontWeight.w900)),
                Text('1 coin = 1 message   ·   🔥 streak $streak'),
                const SizedBox(height: 12),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  FilledButton.tonal(onPressed: () => daily(d), child: const Text('🎁 Daily bonus')),
                  const SizedBox(width: 10),
                  FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.black), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StoreScreen())), child: const Text('Get coins')),
                ]),
              ])),
            const SizedBox(height: 16),
            const Text('Achievements', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              badge('💬', 'First words', msgs >= 1), badge('🗣', 'Chatterbox · 50', msgs >= 50), badge('💞', 'Devoted · 300', msgs >= 300),
              badge('🔥', '3-day streak', streak >= 3), badge('🏆', '7-day streak', streak >= 7), badge('👑', '30-day streak', streak >= 30), badge('🪙', 'Collector · 100', coins >= 100),
            ]),
            const SizedBox(height: 16),
            Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Invite friends, earn 20 🪙 each', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 6),
              const Text('A referral counts once your friend signs up with a Google account and sends 5 messages. Unlimited!', style: TextStyle(color: Colors.white70)),
              const SizedBox(height: 10),
              SelectableText('Your code: $code', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: 2)),
              const SizedBox(height: 10),
              Row(children: [
                FilledButton.icon(onPressed: () { Log.e('share'); Share.share('Meet your AI companions on $appName 💋 Download: $siteUrl  Use my code $code for a bonus!'); },
                    icon: const Icon(Icons.share), label: const Text('Share')),
                const SizedBox(width: 8),
                OutlinedButton(onPressed: claim, child: const Text('Claim rewards')),
              ]),
            ]))),
            ListTile(
              leading: const Icon(Icons.language), title: const Text('Chat language'),
              trailing: DropdownButton<String>(
                value: langs.contains(lang) ? lang : 'English', underline: const SizedBox(),
                items: [for (final l in langs) DropdownMenuItem(value: l, child: Text(l))],
                onChanged: (v) async { if (v == null) return; setState(() => lang = v); (await SharedPreferences.getInstance()).setString('lang', v); },
              )),
            ListTile(leading: const Icon(Icons.privacy_tip_outlined), title: const Text('Privacy Policy'), onTap: () => openUrl('$siteUrl/privacy')),
            ListTile(leading: const Icon(Icons.description_outlined), title: const Text('Terms'), onTap: () => openUrl('$siteUrl/terms')),
            ListTile(leading: const Icon(Icons.delete_outline), title: const Text('Delete all my chats'), onTap: wipe),
            ListTile(leading: const Icon(Icons.logout), title: const Text('Sign out'), onTap: () => FirebaseAuth.instance.signOut()),
          ]);
        },
      );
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
