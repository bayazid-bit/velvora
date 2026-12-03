import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'config.dart';
import 'store.dart';
import 'theme.dart';
import 'util.dart';

/// One-time friendly invite prompt after the user's 20th message.
Future<void> maybeInvitePrompt(BuildContext context) async {
  await Future.delayed(const Duration(milliseconds: 1800));
  try {
    final p = await SharedPreferences.getInstance();
    if (p.getBool('invite_prompt') == true) return;
    final d = UserStore.data.value;
    if (d == null || ((d['msgCount'] ?? 0) as num).toInt() < 20) return;
    await p.setBool('invite_prompt', true);
    if (!context.mounted) return;
    showModalBottomSheet(context: context, backgroundColor: kCard, builder: (_) => SafeArea(child: Padding(
      padding: const EdgeInsets.all(22),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('💗 Enjoying Velvora?', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
        const SizedBox(height: 8),
        const Text('Invite your friends and get 20 free coins for each one who joins and starts chatting.', textAlign: TextAlign.center, style: TextStyle(color: kLav)),
        const SizedBox(height: 16),
        SizedBox(width: double.infinity, height: 50, child: FilledButton.icon(
          onPressed: () { Log.e('share'); Share.share('Meet your AI companions on $appName 💋 Download: $siteUrl  Use my code ${d['ref']} for a bonus!'); },
          icon: const Icon(Icons.share), label: const Text('Share my invite'))),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Maybe later')),
      ]))));
  } catch (_) {}
}
