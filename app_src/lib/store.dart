import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'characters.dart';
import 'util.dart';

/// ONE shared listener on the user document (instead of one per screen) => far fewer Firestore reads.
class RecentStore {
  static final ValueNotifier<List<Char>> list = ValueNotifier([]);
  static StreamSubscription? _s;
  static String? _uid;
  static void start() {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) { stop(); return; }
    if (_uid == u.uid) return;
    stop();
    _uid = u.uid;
    _s = fs.collection('users').doc(u.uid).collection('chats').orderBy('updated', descending: true).limit(8).snapshots().listen(
        (q) { list.value = q.docs.map((d) => Char.fromMap(d.id, d.data())).toList(); }, onError: (_) {});
  }
  static void stop() { _s?.cancel(); _s = null; _uid = null; if (list.value.isNotEmpty) list.value = []; }
}

class UserStore {
  static final ValueNotifier<Map<String, dynamic>?> data = ValueNotifier(null);
  static StreamSubscription? _s;
  static String? _uid;
  static void start() {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) { stop(); return; }
    if (_uid == u.uid) return;
    stop();
    _uid = u.uid;
    _s = fs.collection('users').doc(u.uid).snapshots().listen((s) { data.value = s.data(); });
  }
  static void stop() { _s?.cancel(); _s = null; _uid = null; data.value = null; }
}

Map<String, dynamic>? _cfg;
DateTime? _cfgT;
Future<Map<String, dynamic>> appCfg() async {
  if (_cfg != null && DateTime.now().difference(_cfgT!).inMinutes < 10) return _cfg!;
  try { _cfg = (await fs.collection('config').doc('app').get()).data() ?? {}; } catch (_) { _cfg ??= {}; }
  _cfgT = DateTime.now();
  return _cfg!;
}

List<Char>? _pc;
DateTime? _pcT;
Future<List<Char>> publicChars({bool force = false}) async {
  if (!force && _pc != null && DateTime.now().difference(_pcT!).inMinutes < 15) return _pc!;
  try {
    final q = await fs.collection('characters').where('public', isEqualTo: true).limit(60).get();
    _pc = q.docs.map((d) => Char.fromMap(d.id, d.data())).toList();
    _pcT = DateTime.now();
  } catch (_) {}
  return _pc ?? [];
}
void invalidatePublicChars() { _pcT = null; }

String loveTitle(int lvl) => const ['Stranger', 'Acquaintance', 'Crush', 'Flirt', 'Lover', 'Devoted', 'Obsessed', 'Soulmate'][(lvl - 1).clamp(0, 7).toInt()];
