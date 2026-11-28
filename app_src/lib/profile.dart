import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:share_plus/share_plus.dart';
import 'config.dart';
import 'util.dart';

class Profile extends StatelessWidget {
  const Profile({super.key});

  Future<void> daily(BuildContext c, Map<String, dynamic> d) async {
    final last = (d['lastDaily'] as Timestamp?)?.toDate();
    if (last != null) {
      final h = DateTime.now().difference(last).inHours;
      if (h < 20) { snack(c, 'Come back in about ${20 - h}h for your next bonus'); return; }
    }
    try {
      await fs.collection('users').doc(uid).update({'coins': FieldValue.increment(5), 'lastDaily': FieldValue.serverTimestamp()});
      Log.e('daily');
      if (c.mounted) snack(c, '+5 coins 🪙');
    } catch (_) { if (c.mounted) snack(c, 'Try again in a bit'); }
  }

  Future<void> claim(BuildContext c) async {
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
    if (c.mounted) snack(c, ok > 0 ? '+${ok * 20} coins from $ok friend(s)! 🎉' : '$total joined. Rewards unlock after a friend sends 5 messages.');
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: fs.collection('users').doc(uid).snapshots(),
        builder: (c, s) {
          final d = s.data?.data();
          if (d == null) return const Center(child: CircularProgressIndicator());
          final code = d['ref'] ?? '';
          return ListView(padding: const EdgeInsets.all(16), children: [
            Text(d['name'] ?? 'You', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
            Text(d['email'] ?? '', style: const TextStyle(color: Colors.white54)),
            const SizedBox(height: 16),
            Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(borderRadius: BorderRadius.circular(22),
                gradient: const LinearGradient(colors: [Color(0xFFE91E63), Color(0xFF7E57C2)])),
              child: Column(children: [
                Text('🪙 ${d['coins']}', style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w900)),
                const Text('1 coin = 1 message'),
                const SizedBox(height: 12),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  FilledButton.tonal(onPressed: () => daily(context, d), child: const Text('Daily +5')),
                  const SizedBox(width: 10),
                  FilledButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StoreScreen())), child: const Text('Get coins')),
                ]),
              ])),
            const SizedBox(height: 16),
            Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Invite friends, earn 20 🪙 each', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 6),
              const Text('A referral counts once your friend signs up with a Google account and sends 5 messages. No limit!', style: TextStyle(color: Colors.white70)),
              const SizedBox(height: 10),
              SelectableText('Your code: $code', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: 2)),
              const SizedBox(height: 10),
              Row(children: [
                FilledButton.icon(onPressed: () { Log.e('share'); Share.share('Meet your AI companions on $appName 💋 Download: $siteUrl  Use my code $code for a bonus!'); },
                    icon: const Icon(Icons.share), label: const Text('Share')),
                const SizedBox(width: 8),
                OutlinedButton(onPressed: () => claim(context), child: const Text('Claim rewards')),
              ]),
            ]))),
            ListTile(leading: const Icon(Icons.privacy_tip_outlined), title: const Text('Privacy Policy'), onTap: () => openUrl('$siteUrl/privacy')),
            ListTile(leading: const Icon(Icons.description_outlined), title: const Text('Terms'), onTap: () => openUrl('$siteUrl/terms')),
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
      'coins': p['coins'], 'price': p['price'], 'txRef': ref, 'status': 'pending', 'createdAt': FieldValue.serverTimestamp()});
    Log.e('order', {'coins': p['coins']});
    if (c.mounted) snack(c, 'Order received! Coins are added after verification (usually within a few hours).');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Get coins 🪙')),
        body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: fs.collection('config').doc('store').snapshots(),
          builder: (c, s) {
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
