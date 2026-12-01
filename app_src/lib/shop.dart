import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'store.dart';
import 'theme.dart';
import 'util.dart';

class StoreScreen extends StatefulWidget {
  const StoreScreen({super.key});
  @override State<StoreScreen> createState() => _SS();
}

class _SS extends State<StoreScreen> {
  Map<String, dynamic> cfg = {};
  List<Map<String, dynamic>> orders = [];
  bool loading = true, busy = false;
  int pack = -1, method = -1;
  final ref = TextEditingController();

  List<Map<String, dynamic>> get packs => ((cfg['packs'] as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  List<Map<String, dynamic>> get methods => ((cfg['methods'] as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).where((m) => m['enabled'] != false).toList();

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    try {
      cfg = (await fs.collection('config').doc('store').get()).data() ?? {};
      await loadOrders();
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  Future<void> loadOrders() async {
    final q = await fs.collection('orders').where('uid', isEqualTo: uid).limit(20).get();
    int ms(Map<String, dynamic> o) => ((o['createdAt'] as Timestamp?)?.millisecondsSinceEpoch) ?? DateTime.now().millisecondsSinceEpoch;
    orders = q.docs.map((d) => d.data()).toList()..sort((a, b) => ms(b).compareTo(ms(a)));
  }

  String refLabel(String type) => type == 'giftcode' ? 'Gift card code' : type == 'wallet' ? 'Transaction ID (TrxID)' : 'Transaction hash / order ID';

  Future<void> submit() async {
    final p = packs[pack], m = methods[method];
    final r = ref.text.trim();
    if (r.length < 6) { snack(context, 'Please paste the full ${refLabel('${m['type']}').toLowerCase()} so we can verify your payment.'); return; }
    if (orders.where((o) => o['status'] == 'pending').length >= 3) { snack(context, 'You already have 3 orders waiting for verification. Please wait for them to finish.'); return; }
    setState(() => busy = true);
    try {
      await fs.collection('orders').add({
        'uid': uid, 'email': FirebaseAuth.instance.currentUser?.email ?? '',
        'coins': p['coins'], 'price': p['price'], 'usd': p['usd'] ?? 0,
        'methodId': m['id'] ?? '', 'methodName': m['name'] ?? '', 'methodType': m['type'] ?? 'crypto',
        'txRef': r, 'status': 'pending', 'createdAt': FieldValue.serverTimestamp(),
      });
      Log.e('order', {'coins': p['coins'], 'm': m['id'] ?? ''});
      ref.clear();
      await loadOrders();
      if (mounted) {
        setState(() { pack = -1; method = -1; });
        showDialog(context: context, builder: (_) => AlertDialog(
          title: const Text('✅ Order received'),
          content: Text('We will check your payment and add ${p['coins']} coins to your balance. This usually takes ${cfg['eta'] ?? 'a few hours'}. You can follow the status under "Your orders" below.'),
          actions: [FilledButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))]));
      }
    } catch (e) { if (mounted) snack(context, 'Failed: $e'); }
    if (mounted) setState(() => busy = false);
  }

  Widget head(String n, String t) => Padding(padding: const EdgeInsets.only(top: 20, bottom: 10), child: Row(children: [
        Container(width: 26, height: 26, alignment: Alignment.center, decoration: const BoxDecoration(shape: BoxShape.circle, gradient: kGrad), child: Text(n, style: const TextStyle(fontWeight: FontWeight.w900))),
        const SizedBox(width: 10), Text(t, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))]));

  Widget packCard(Map<String, dynamic> p, int i) {
    final sel = pack == i;
    final usd = ((p['usd'] ?? 0) as num).toDouble(), coins = ((p['coins'] ?? 0) as num).toInt();
    final cents = (usd > 0 && coins > 0) ? '${(usd / coins * 100).toStringAsFixed(1)}¢ per message' : '';
    final badge = (p['badge'] ?? '').toString();
    return GestureDetector(
      onTap: () => setState(() => pack = i),
      child: Stack(clipBehavior: Clip.none, children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 180), margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: sel ? const Color(0x33FF3FA4) : kCard, borderRadius: BorderRadius.circular(18), border: Border.all(color: sel ? kPink : kBorder.withOpacity(0.5), width: sel ? 2 : 1.2)),
          child: Row(children: [
            const Text('🪙', style: TextStyle(fontSize: 34)), const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('$coins coins', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
              if (cents.isNotEmpty) Text(cents, style: const TextStyle(color: kLav, fontSize: 12)),
            ])),
            Text('${p['price']}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white)),
          ])),
        if (badge.isNotEmpty) Positioned(top: -6, right: 14, child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: kPink, borderRadius: BorderRadius.circular(8)), child: Text(badge, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900)))),
      ]),
    );
  }

  Widget methodTile(Map<String, dynamic> m, int i) {
    final sel = method == i;
    final label = m['type'] == 'giftcode' ? 'Gift card code' : m['type'] == 'wallet' ? 'Mobile wallet' : 'Crypto';
    return GestureDetector(
      onTap: () => setState(() => method = i),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180), margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: sel ? const Color(0x33FF3FA4) : kCard, borderRadius: BorderRadius.circular(16), border: Border.all(color: sel ? kPink : kBorder.withOpacity(0.5), width: sel ? 2 : 1.2)),
        child: Row(children: [
          Text((m['emoji'] ?? '💳').toString(), style: const TextStyle(fontSize: 26)), const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text((m['name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            Text('$label${(m['network'] ?? '').toString().isEmpty ? '' : ' · ${m['network']}'}', style: const TextStyle(color: kLav, fontSize: 12)),
          ])),
          if (sel) const Icon(Icons.check_circle, color: kPink),
        ])),
    );
  }

  Widget instructions() {
    final p = packs[pack], m = methods[method];
    final type = (m['type'] ?? 'crypto').toString(), addr = (m['address'] ?? '').toString(), note = (m['note'] ?? '').toString();
    return Container(
      padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(18), border: Border.all(color: kPink.withOpacity(0.6))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(type == 'giftcode' ? 'Create a gift card worth ${p['price']}' : 'Send exactly ${p['price']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text('Pack: ${p['coins']} coins via ${m['name']}', style: const TextStyle(color: kLav)),
        if (addr.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text((m['network'] ?? 'Address').toString(), style: const TextStyle(color: kLav, fontSize: 12)),
          const SizedBox(height: 4),
          Container(padding: const EdgeInsets.fromLTRB(12, 4, 4, 4), decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(12)), child: Row(children: [
            Expanded(child: SelectableText(addr, style: const TextStyle(fontFamily: 'monospace', fontSize: 13))),
            IconButton(icon: const Icon(Icons.copy, size: 18), onPressed: () { Clipboard.setData(ClipboardData(text: addr)); snack(context, 'Copied'); }),
          ])),
        ],
        if (note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(note, style: const TextStyle(color: Colors.white70, height: 1.4))),
        if (type == 'crypto') const Padding(padding: EdgeInsets.only(top: 10), child: Text('⚠ Use exactly the network shown above. Sending on another network can lose your funds.', style: TextStyle(color: Color(0xFFFFB84D), fontSize: 12.5))),
        if (type == 'giftcode') const Padding(padding: EdgeInsets.only(top: 10), child: Text('🔐 The code is read once by our team to add your coins. Never share it with anyone else.', style: TextStyle(color: kLav, fontSize: 12.5))),
        const SizedBox(height: 14),
        TextField(controller: ref, decoration: InputDecoration(labelText: refLabel(type), filled: true, fillColor: Colors.black26, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none))),
        const SizedBox(height: 12),
        SizedBox(width: double.infinity, height: 50, child: DecoratedBox(decoration: BoxDecoration(gradient: kGrad, borderRadius: BorderRadius.circular(26)),
          child: TextButton(onPressed: busy ? null : submit, child: Text(busy ? 'Submitting…' : 'I have paid, submit order', style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800))))),
      ]),
    );
  }

  Widget orderTile(Map<String, dynamic> o) {
    final st = (o['status'] ?? 'pending').toString();
    final col = st == 'approved' ? Colors.greenAccent : st == 'rejected' ? Colors.redAccent : Colors.amber;
    final t = (o['createdAt'] as Timestamp?)?.toDate();
    return Container(margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${o['coins']} coins · ${o['price']}', style: const TextStyle(fontWeight: FontWeight.w800)),
          Text('${o['methodName'] ?? ''}${t != null ? ' · ${fmtTime(t)}' : ''}', style: const TextStyle(color: kLav, fontSize: 12)),
        ])),
        Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: col.withOpacity(0.15), borderRadius: BorderRadius.circular(10)),
            child: Text(st == 'approved' ? '✓ Added' : st == 'rejected' ? 'Rejected' : 'Checking…', style: TextStyle(color: col, fontWeight: FontWeight.w800, fontSize: 12))),
      ]));
  }

  @override
  Widget build(BuildContext context) {
    final ps = loading ? <Map<String, dynamic>>[] : packs, ms = loading ? <Map<String, dynamic>>[] : methods;
    return Scaffold(
      appBar: AppBar(title: const Text('Get coins')),
      body: loading ? const Center(child: CircularProgressIndicator()) : (ps.isEmpty || ms.isEmpty)
          ? Center(child: Padding(padding: const EdgeInsets.all(30), child: Text((cfg['info'] ?? 'The store is being set up. Check back soon! In the meantime, claim your daily spin and invite friends for free coins.').toString(), textAlign: TextAlign.center, style: const TextStyle(color: kLav))))
          : ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
              Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), gradient: kGrad),
                child: Row(children: [
                  const Text('🪙', style: TextStyle(fontSize: 36)), const SizedBox(width: 12),
                  Expanded(child: ValueListenableBuilder<Map<String, dynamic>?>(valueListenable: UserStore.data, builder: (c, d, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Your balance', style: TextStyle(color: Colors.white70)),
                    Text('${d?['coins'] ?? 0} coins', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                  ]))),
                  const Text('1 coin = 1 message', style: TextStyle(fontSize: 12, color: Colors.white70)),
                ])),
              head('1', 'Choose a pack'),
              for (int i = 0; i < ps.length; i++) packCard(ps[i], i),
              head('2', 'Choose how to pay'),
              for (int i = 0; i < ms.length; i++) methodTile(ms[i], i),
              if (pack >= 0 && method >= 0) ...[head('3', 'Pay and confirm'), instructions()],
              if (orders.isNotEmpty) ...[head('✓', 'Your orders'), for (final o in orders) orderTile(o)],
              if ((cfg['info'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 18), child: Text(cfg['info'].toString(), style: const TextStyle(color: Colors.white54, fontSize: 12.5, height: 1.4))),
              const Padding(padding: EdgeInsets.only(top: 10), child: Text('Free coins: daily lucky wheel, quests and inviting friends.', style: TextStyle(color: Colors.white38, fontSize: 12))),
            ]),
    );
  }
}
