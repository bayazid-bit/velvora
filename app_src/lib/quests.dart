import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:share_plus/share_plus.dart';
import 'config.dart';
import 'daily.dart';
import 'store.dart';
import 'theme.dart';
import 'util.dart';

int questProgress(Map<String, dynamic>? d) {
  if (d == null) return 0;
  return (((d['msgCount'] ?? 0) as num).toInt() - ((d['questBase'] ?? 0) as num).toInt()).clamp(0, 10).toInt();
}

bool questCooled(Map<String, dynamic>? d) {
  final last = (d?['lastQuest'] as Timestamp?)?.toDate();
  return last == null || DateTime.now().difference(last).inHours >= 20;
}

bool questReady(Map<String, dynamic>? d) => d != null && questProgress(d) >= 10 && questCooled(d);

Future<void> claimQuest(BuildContext c, Map<String, dynamic> d) async {
  try {
    await fs.collection('users').doc(uid).update({'coins': FieldValue.increment(5), 'lastQuest': FieldValue.serverTimestamp(), 'questBase': ((d['msgCount'] ?? 0) as num).toInt()});
    Log.e('daily', {'quest': 1});
    if (c.mounted) snack(c, '✅ Quest complete! +5 coins');
  } catch (_) { if (c.mounted) snack(c, 'Try again in a bit'); }
}

/// Thin bar above the bottom navigation: "3/10 Send 10 messages  +5 coins"
class QuestBar extends StatefulWidget {
  const QuestBar({super.key});
  @override State<QuestBar> createState() => _QBS();
}

class _QBS extends State<QuestBar> {
  bool hidden = false;
  @override
  Widget build(BuildContext context) {
    if (hidden) return const SizedBox();
    return ValueListenableBuilder<Map<String, dynamic>?>(
      valueListenable: UserStore.data,
      builder: (c, d, _) {
        if (d == null) return const SizedBox();
        final p = questProgress(d), ready = questReady(d), cooled = questCooled(d);
        return Container(
          height: 50, padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF2B2670), Color(0xFF3A2C8A)])),
          child: Row(children: [
            InkWell(onTap: () => setState(() => hidden = true), child: Container(width: 30, height: 30, decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(8)), child: const Icon(Icons.close, size: 16))),
            const SizedBox(width: 10),
            Text(cooled ? '$p/10' : '✓', style: const TextStyle(color: kPink, fontWeight: FontWeight.w900)),
            const SizedBox(width: 8),
            Expanded(child: Text(cooled ? 'Send 10 messages' : 'Quest done. Next one tomorrow', style: const TextStyle(fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis)),
            if (ready) FilledButton(style: FilledButton.styleFrom(backgroundColor: kPink, visualDensity: VisualDensity.compact), onPressed: () => claimQuest(context, d), child: const Text('Claim +5 🪙'))
            else Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(10)), child: const Text('🪙 +5', style: TextStyle(fontWeight: FontWeight.w700))),
          ]),
        );
      },
    );
  }
}

class QuestsScreen extends StatelessWidget {
  const QuestsScreen({super.key});

  Widget card(String emoji, String title, String sub, String reward, {Widget? action, double? progress}) => Container(
        margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(18), border: Border.all(color: kBorder.withOpacity(0.5))),
        child: Column(children: [
          Row(children: [
            Text(emoji, style: const TextStyle(fontSize: 30)), const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              Text(sub, style: const TextStyle(color: kLav, fontSize: 12)),
            ])),
            Text(reward, style: const TextStyle(fontWeight: FontWeight.w800)),
            if (action != null) ...[const SizedBox(width: 10), action],
          ]),
          if (progress != null) Padding(padding: const EdgeInsets.only(top: 10), child: ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: progress, minHeight: 7, color: kPink, backgroundColor: Colors.white12))),
        ]),
      );

  @override
  Widget build(BuildContext context) => SafeArea(child: ValueListenableBuilder<Map<String, dynamic>?>(
        valueListenable: UserStore.data,
        builder: (c, d, _) => ListView(padding: const EdgeInsets.all(16), children: [
          Padding(padding: const EdgeInsets.only(bottom: 14), child: Align(alignment: Alignment.centerLeft, child: gradText('Rewards', 30))),
          card('🎁', 'Daily check-in', 'Bigger bonus with every streak day', '+5 to 10 🪙',
              action: dailyReady(d) ? FilledButton(onPressed: () => claimDaily(context, d!), child: const Text('Claim')) : const Text('✓ done', style: TextStyle(color: kLav))),
          card('💬', 'Send 10 messages', 'Chat with any character', '+5 🪙', progress: questCooled(d) ? questProgress(d) / 10 : 1,
              action: questReady(d) ? FilledButton(onPressed: () => claimQuest(context, d!), child: const Text('Claim')) : Text(questCooled(d) ? '${questProgress(d)}/10' : '✓ done', style: const TextStyle(color: kLav))),
          card('👯', 'Invite a friend', 'They sign up and send 5 messages', '+20 🪙',
              action: FilledButton(onPressed: () { Log.e('share'); Share.share('Meet your AI companions on $appName 💋 Download: $siteUrl  Use my code ${d?['ref'] ?? ''} for a bonus!'); }, child: const Text('Share'))),
          card('🔓', 'Unlock a gallery photo', 'Open any character and tap a locked photo', '8 🪙 or love level'),
          card('🎭', 'Create a character', 'Use "Write it for me" to do it in seconds', 'Share it with everyone'),
        ]),
      ));
}
