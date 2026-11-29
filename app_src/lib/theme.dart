import 'package:flutter/material.dart';

const kBg = Color(0xFF060521);
const kNav = Color(0xFF100E2E);
const kCard = Color(0xFF161432);
const kCard2 = Color(0xFF1B1840);
const kBorder = Color(0xFF4B3FA6);
const kLav = Color(0xFFB8A8FF);
const kPink = Color(0xFFFF3FA4);
const kViolet = Color(0xFF8E2DE2);

const kGrad = LinearGradient(colors: [kPink, kViolet]);

ShaderMask gradText(String t, double size) => ShaderMask(
    shaderCallback: (r) => kGrad.createShader(r),
    child: Text(t, style: TextStyle(fontSize: size, fontWeight: FontWeight.w900, letterSpacing: 1.2, color: Colors.white)));

Widget pill(String t, {bool filled = false, Color? color}) => Container(
    margin: const EdgeInsets.only(right: 6),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(color: filled ? (color ?? kViolet) : const Color(0x33000000), borderRadius: BorderRadius.circular(10), border: filled ? null : Border.all(color: kBorder)),
    child: Text(t, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white)));

String two(int n) => n.toString().padLeft(2, '0');
String fmtTime(DateTime t) => '${two(t.day)}/${two(t.month)}/${t.year} ${two(t.hour)}:${two(t.minute)}';
