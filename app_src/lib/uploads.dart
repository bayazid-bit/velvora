import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as im;
import 'package:image_picker/image_picker.dart';
import 'config.dart';
import 'util.dart';

/// Lets the user pick a photo from the gallery, shrinks it and uploads it to our image storage.
/// kind: 'avatar' (profile picture) or 'char' (character portrait). Returns the image URL or null.
Future<String?> pickAndUpload(BuildContext context, {required String kind}) async {
  try {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 720, maxHeight: 1080, imageQuality: 80);
    if (x == null) return null;
    Uint8List bytes = await x.readAsBytes();
    if (bytes.length > 500 * 1024) {
      final d = im.decodeImage(bytes);
      if (d == null) throw Exception('Unsupported image. Please choose a JPG or PNG photo.');
      final r = d.width > 640 ? im.copyResize(d, width: 640) : d;
      bytes = Uint8List.fromList(im.encodeJpg(r, quality: 78));
    }
    final tok = await FirebaseAuth.instance.currentUser!.getIdToken();
    final r = await http.post(Uri.parse('$workerUrl/upload?kind=$kind'),
        headers: {'Authorization': 'Bearer $tok', 'Content-Type': 'application/octet-stream'}, body: bytes).timeout(const Duration(seconds: 60));
    if (r.statusCode == 429) throw Exception('Upload limit reached for now. Please try again later.');
    if (r.statusCode == 501) throw Exception('Photo uploads are not switched on yet.');
    if (r.statusCode != 200) throw Exception('Upload failed (${r.statusCode}). Try a smaller photo.');
    return (jsonDecode(r.body) as Map<String, dynamic>)['url'] as String;
  } catch (e) {
    if (context.mounted) snack(context, '$e'.replaceFirst('Exception: ', ''));
    return null;
  }
}
