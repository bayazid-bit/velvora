import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:ota_update/ota_update.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'config.dart';
import 'util.dart';

Future<void> checkUpdate(BuildContext ctx) async {
  try {
    final r = await http.get(Uri.parse('https://api.github.com/repos/$ghRepo/releases/latest'),
        headers: {'Accept': 'application/vnd.github+json'}).timeout(const Duration(seconds: 10));
    if (r.statusCode != 200) return;
    final j = jsonDecode(r.body);
    final latest = int.tryParse((j['tag_name'] as String).replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    final info = await PackageInfo.fromPlatform();
    final cur = int.tryParse(info.buildNumber) ?? 0;
    if (latest <= cur) return;
    final assets = (j['assets'] as List).where((a) => (a['name'] as String).endsWith('.apk')).toList();
    if (assets.isEmpty) return;
    final url = assets.first['browser_download_url'] as String;
    final notes = (j['body'] ?? '').toString();
    if (!ctx.mounted) return;
    showDialog(context: ctx, barrierDismissible: false, builder: (_) => _UpdDlg(url: url, notes: notes, force: notes.contains('[force]')));
  } catch (_) {}
}

class _UpdDlg extends StatefulWidget {
  final String url, notes; final bool force;
  const _UpdDlg({required this.url, required this.notes, required this.force});
  @override State<_UpdDlg> createState() => _UpdState();
}

class _UpdState extends State<_UpdDlg> {
  bool run = false; double? prog; String status = '';
  void start() {
    setState(() => run = true);
    OtaUpdate().execute(widget.url, destinationFilename: 'velvora.apk').listen((e) {
      if (!mounted) return;
      setState(() {
        status = e.status.name;
        if (e.status == OtaStatus.DOWNLOADING) prog = (double.tryParse(e.value ?? '') ?? 0) / 100;
      });
    }, onError: (_) {
      openUrl(widget.url);
      if (mounted) setState(() => run = false);
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('✨ New version available'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.notes.replaceAll('[force]', '').trim().isEmpty ? 'Bug fixes and improvements.' : widget.notes.replaceAll('[force]', '').trim()),
          if (run) ...[const SizedBox(height: 16), LinearProgressIndicator(value: prog), const SizedBox(height: 6), Text(status)],
        ]),
        actions: [
          if (!widget.force && !run) TextButton(onPressed: () => Navigator.pop(context), child: const Text('Later')),
          if (!run) FilledButton(onPressed: start, child: const Text('Update now')),
        ],
      );
}

/// After an update, show the release notes once.
Future<void> maybeWhatsNew(BuildContext ctx) async {
  try {
    final info = await PackageInfo.fromPlatform();
    final cur = int.tryParse(info.buildNumber) ?? 0;
    final p = await SharedPreferences.getInstance();
    final seen = p.getInt('seen_build');
    await p.setInt('seen_build', cur);
    if (seen == null || seen >= cur) return;
    final r = await http.get(Uri.parse('https://api.github.com/repos/$ghRepo/releases/tags/v$cur'), headers: {'Accept': 'application/vnd.github+json'}).timeout(const Duration(seconds: 10));
    if (r.statusCode != 200) return;
    final notes = ((jsonDecode(r.body)['body'] ?? '') as String).replaceAll('[force]', '').trim();
    if (notes.isEmpty || !ctx.mounted) return;
    showDialog(context: ctx, builder: (_) => AlertDialog(
      title: const Text("✨ What's new"),
      content: SingleChildScrollView(child: Text(notes)),
      actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Nice!'))]));
  } catch (_) {}
}
