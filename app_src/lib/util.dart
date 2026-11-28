import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

final fs = FirebaseFirestore.instance;
String get uid => FirebaseAuth.instance.currentUser!.uid;

void snack(BuildContext c, String m) =>
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));

Future<void> openUrl(String u) async {
  await launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication);
}

class Log {
  static void e(String type, [Map<String, dynamic>? d]) {
    () async {
      try {
        final u = FirebaseAuth.instance.currentUser;
        if (u == null) return;
        await fs.collection('events').add({'uid': u.uid, 'type': type, 'data': d ?? {}, 't': FieldValue.serverTimestamp()});
        await FirebaseAnalytics.instance.logEvent(name: type.replaceAll(RegExp('[^a-zA-Z0-9_]'), '_'));
      } catch (_) {}
    }();
  }
}

Future<void> ensureUser() async {
  final u = FirebaseAuth.instance.currentUser!;
  final ref = fs.collection('users').doc(u.uid);
  final s = await ref.get();
  if (s.exists) {
    await ref.update({'lastSeen': FieldValue.serverTimestamp()});
    return;
  }
  final code = u.uid.substring(0, 8).toUpperCase();
  final b = fs.batch();
  b.set(ref, {
    'name': u.displayName ?? '', 'email': u.email ?? '', 'coins': 30, 'msgCount': 0,
    'lastDaily': FieldValue.serverTimestamp(), 'ref': code, 'ageOk': true, 'banned': false,
    'createdAt': FieldValue.serverTimestamp(), 'lastSeen': FieldValue.serverTimestamp(),
  });
  b.set(fs.collection('refcodes').doc(code), {'uid': u.uid});
  await b.commit();
  final p = await SharedPreferences.getInstance();
  final rc = (p.getString('refcode') ?? '').trim().toUpperCase();
  if (rc.isNotEmpty && rc != code) {
    try {
      final r = await fs.collection('refcodes').doc(rc).get();
      if (r.exists) {
        await fs.collection('referrals').doc(u.uid).set({'referrer': r['uid'], 't': FieldValue.serverTimestamp()});
      }
    } catch (_) {}
  }
  Log.e('signup');
}
