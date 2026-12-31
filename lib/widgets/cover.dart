import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import '../core/fmt.dart';
import '../core/theme.dart';

/// Cover art from the web or this phone, or a drawing made from [seed].
class CoverArt extends StatelessWidget {
  const CoverArt(this.seed, {super.key, this.size, this.radius = 12, this.path, this.round = false});
  final String seed;
  final double? size;
  final double radius;
  final String? path;
  final bool round;
  @override
  Widget build(BuildContext context) {
    final drawn = CustomPaint(painter: _P(seed));
    final child = path == null
        ? drawn
        : path!.startsWith('https://')
        ? Image.network(path!, fit: BoxFit.cover, cacheWidth: size == null ? null : (size! * MediaQuery.devicePixelRatioOf(context)).round(), errorBuilder: (_, __, ___) => drawn, loadingBuilder: (_, image, progress) => progress == null ? image : drawn)
        : Image.file(File(path!), fit: BoxFit.cover, errorBuilder: (_, __, ___) => drawn);
    final r = round ? BorderRadius.circular(999) : BorderRadius.circular(radius);
    final w = ClipRRect(borderRadius: r, child: AspectRatio(aspectRatio: 1, child: child));
    return size == null ? w : SizedBox(width: size, height: size, child: w);
  }
}

class _P extends CustomPainter {
  _P(this.seed);
  final String seed;
  static const pal = [
    [Color(0xFFB2F01E), Color(0xFF0A1300)], [Color(0xFF338CED), Color(0xFF06182C)], [Color(0xFFE76624), Color(0xFF2A0F02)],
    [Color(0xFFE24D8B), Color(0xFF2B0716)], [Color(0xFF00A888), Color(0xFF002A22)], [Color(0xFFF5B83D), Color(0xFF2B1D00)],
  ];
  @override
  void paint(Canvas c, Size s) {
    final h = hashStr(seed);
    final p = pal[h % pal.length];
    final r = Random(h);
    c.drawRect(Offset.zero & s, Paint()..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [p[1], C.bg]).createShader(Offset.zero & s));
    final ring = Paint()..style = PaintingStyle.stroke..color = p[0].withAlpha(200)..strokeWidth = s.width * .04;
    final cx = s.width * (.3 + r.nextDouble() * .4), cy = s.height * (.3 + r.nextDouble() * .4);
    for (var i = 1; i <= 3; i++) {
      c.drawCircle(Offset(cx, cy), s.width * .14 * i, ring..color = p[0].withAlpha(230 - i * 60));
    }
    c.drawCircle(Offset(cx, cy), s.width * .07, Paint()..color = p[0]);
    final bar = Paint()..color = p[0].withAlpha(60);
    for (var i = 0; i < 4; i++) {
      final x = s.width * (.08 + i * .06);
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, s.height * .78, s.width * .035, s.height * (.1 + r.nextDouble() * .1)), const Radius.circular(3)), bar);
    }
  }
  @override
  bool shouldRepaint(_P o) => o.seed != seed;
}
