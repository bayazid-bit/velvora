import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'store.dart';
import 'theme.dart';
import 'util.dart';

bool dailyReady(Map<String, dynamic>? d) {
  if (d == null) return false;
  final last = (d['lastDaily'] as Timestamp?)?.toDate();
  return last == null || DateTime.now().difference(last).inHours >= 20;
}

/// Opens the lucky wheel if the daily bonus is ready.
Future<void> claimDaily(BuildContext c, Map<String, dynamic> d) async {
  final last = (d['lastDaily'] as Timestamp?)?.toDate();
  if (last != null && DateTime.now().difference(last).inHours < 20) {
    snack(c, 'Come back in about ${20 - DateTime.now().difference(last).inHours}h for your next spin');
    return;
  }
  await showDialog(context: c, barrierDismissible: false, builder: (_) => WheelDialog(d: d));
}

class WheelDialog extends StatefulWidget {
  final Map<String, dynamic> d;
  const WheelDialog({super.key, required this.d});
  @override State<WheelDialog> createState() => _WDS();
}

class _WDS extends State<WheelDialog> with SingleTickerProviderStateMixin {
  static const vals = [5, 10, 6, 8, 7, 9];
  static const weights = [30, 3, 25, 15, 17, 10];
  late final AnimationController ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200));
  late final Animation<double> rot;
  int idx = 0;
  bool spun = false, done = false;
  String msg = '';

  @override
  void initState() {
    super.initState();
    final total = weights.fold<int>(0, (a, b) => a + b);
    int r = math.Random().nextInt(total), acc = 0;
    for (int i = 0; i < weights.length; i++) { acc += weights[i]; if (r < acc) { idx = i; break; } }
    final seg = 2 * math.pi / vals.length;
    rot = Tween<double>(begin: 0, end: 2 * math.pi * 6 - (idx + 0.5) * seg).animate(CurvedAnimation(parent: ctrl, curve: Curves.easeOutCubic));
    ctrl.addStatusListener((s) { if (s == AnimationStatus.completed) award(); });
  }

  @override
  void dispose() { ctrl.dispose(); super.dispose(); }

  Future<void> award() async {
    final last = (widget.d['lastDaily'] as Timestamp?)?.toDate();
    int streak = ((widget.d['streak'] ?? 0) as num).toInt();
    streak = (last != null && DateTime.now().difference(last).inHours <= 48) ? streak + 1 : 1;
    final bonus = vals[idx];
    try {
      await fs.collection('users').doc(uid).update({'coins': FieldValue.increment(bonus), 'lastDaily': FieldValue.serverTimestamp(), 'streak': streak});
      Log.e('daily', {'streak': streak, 'won': bonus});
      HapticFeedback.heavyImpact();
      if (mounted) setState(() { done = true; msg = '🎉 You won $bonus coins!\n🔥 Day $streak streak'; });
    } catch (_) {
      if (mounted) setState(() { done = true; msg = 'Could not save your prize. Try again later.'; });
    }
  }

  @override
  Widget build(BuildContext context) => Dialog(
        backgroundColor: kCard, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(padding: const EdgeInsets.all(20), child: Column(mainAxisSize: MainAxisSize.min, children: [
          gradText('Lucky Wheel', 26),
          const SizedBox(height: 4),
          const Text('Spin once a day for 5 to 10 coins', style: TextStyle(color: kLav)),
          const SizedBox(height: 10),
          const Icon(Icons.arrow_drop_down, size: 44, color: Colors.white),
          Transform.translate(offset: const Offset(0, -14), child: AnimatedBuilder(animation: rot, builder: (_, __) => Transform.rotate(angle: rot.value,
              child: Container(decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 4), boxShadow: const [BoxShadow(color: Color(0x88FF3FA4), blurRadius: 24)]),
                  child: const CustomPaint(size: Size(240, 240), painter: _WheelPainter(vals)))))),
          if (done) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(msg, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
          if (!spun) SizedBox(width: double.infinity, height: 50, child: FilledButton(onPressed: () { setState(() => spun = true); ctrl.forward(); }, child: const Text('SPIN', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)))),
          if (spun && !done) const Padding(padding: EdgeInsets.all(14), child: Text('Spinning…', style: TextStyle(color: kLav))),
          if (done) SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Awesome'))),
        ])),
      );
}

class _WheelPainter extends CustomPainter {
  final List<int> vals;
  const _WheelPainter(this.vals);
  @override
  void paint(Canvas c, Size s) {
    final r = s.width / 2; final center = Offset(r, r); final seg = 2 * math.pi / vals.length;
    for (int i = 0; i < vals.length; i++) {
      c.drawArc(Rect.fromCircle(center: center, radius: r), -math.pi / 2 + i * seg, seg, true, Paint()..color = i.isEven ? kPink : kViolet);
      final tp = TextPainter(text: TextSpan(text: '${vals[i]}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Colors.white)), textDirection: TextDirection.ltr)..layout();
      final ang = -math.pi / 2 + (i + 0.5) * seg;
      final pos = center + Offset(math.cos(ang), math.sin(ang)) * (r * 0.66);
      c.save(); c.translate(pos.dx, pos.dy); c.rotate(ang + math.pi / 2); tp.paint(c, Offset(-tp.width / 2, -tp.height / 2)); c.restore();
    }
    c.drawCircle(center, r * 0.11, Paint()..color = Colors.white);
  }
  @override bool shouldRepaint(covariant CustomPainter old) => false;
}

class DailyBanner extends StatelessWidget {
  const DailyBanner({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Map<String, dynamic>?>(
        valueListenable: UserStore.data,
        builder: (c, d, _) {
          if (!dailyReady(d)) return const SizedBox();
          final streak = ((d!['streak'] ?? 0) as num).toInt();
          return Container(
            margin: const EdgeInsets.fromLTRB(0, 6, 0, 6), padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), gradient: kGrad, boxShadow: const [BoxShadow(color: Color(0x55FF3FA4), blurRadius: 14)]),
            child: Row(children: [
              const Text('🎡', style: TextStyle(fontSize: 28)), const SizedBox(width: 10),
              Expanded(child: Text(streak > 0 ? 'Your daily spin is ready!\nKeep your 🔥 $streak-day streak alive' : 'Your daily spin is ready!', style: const TextStyle(fontWeight: FontWeight.w700))),
              FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.black), onPressed: () => claimDaily(context, d), child: const Text('Spin')),
            ]),
          );
        },
      );
}
