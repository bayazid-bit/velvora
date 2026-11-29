import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'store.dart';
import 'theme.dart';
import 'util.dart';

bool dailyReady(Map<String, dynamic>? d) {
  if (d == null) return false;
  final last = (d['lastDaily'] as Timestamp?)?.toDate();
  return last == null || DateTime.now().difference(last).inHours >= 20;
}

Future<void> claimDaily(BuildContext c, Map<String, dynamic> d) async {
  final last = (d['lastDaily'] as Timestamp?)?.toDate();
  int streak = ((d['streak'] ?? 0) as num).toInt();
  if (last != null && DateTime.now().difference(last).inHours < 20) {
    snack(c, 'Come back in about ${20 - DateTime.now().difference(last).inHours}h for your next bonus');
    return;
  }
  streak = (last != null && DateTime.now().difference(last).inHours <= 48) ? streak + 1 : 1;
  final bonus = 5 + (streak - 1).clamp(0, 5).toInt();
  try {
    await fs.collection('users').doc(uid).update({'coins': FieldValue.increment(bonus), 'lastDaily': FieldValue.serverTimestamp(), 'streak': streak});
    Log.e('daily', {'streak': streak});
    if (c.mounted) snack(c, '🔥 Day $streak streak! +$bonus coins');
  } catch (_) { if (c.mounted) snack(c, 'Try again in a bit'); }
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
              const Text('🎁', style: TextStyle(fontSize: 28)), const SizedBox(width: 10),
              Expanded(child: Text(streak > 0 ? 'Daily bonus ready!\nKeep your 🔥 $streak-day streak alive' : 'Your daily bonus is ready!', style: const TextStyle(fontWeight: FontWeight.w700))),
              FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.black), onPressed: () => claimDaily(context, d), child: const Text('Claim')),
            ]),
          );
        },
      );
}
