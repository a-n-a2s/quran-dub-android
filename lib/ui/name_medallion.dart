// أسماء الله الحسنى (يوم 14، طلب أنس): ألوان الأسماء، والزخرفة المتحركة حول
// الاسم المفتوح بدل الدائرة البسيطة.
//
// - كل اسم له لون من خمسة (ذهبي، فيروزي، وردي، سماوي، بنفسجي) بتدرّج على
//   النص نفسه، ودرجاته أغمق بالوضع الفاتح حتى يبقى واضحًا.
// - الزخرفة: حلقة خارجية تُرسم وهي تنفتح، وحلقة نقاط، ونجمة ثمانية (مثل علامة
//   الحزب بالمصحف) تدور ببطء، ودائرة داخلية بتوهّج يتنفّس.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_theme.dart';

/// لون الاسم رقم [n] (من 1): لونان للتدرّج، حسب الوضع الليلي/النهاري.
List<Color> nameHue(int n, bool dark) {
  const darkHues = [
    [Color(0xFFF8E7AE), Color(0xFFDDB45C)], // ذهبي
    [Color(0xFFB4F2E8), Color(0xFF52C7B8)], // فيروزي
    [Color(0xFFFBD5CB), Color(0xFFE8957F)], // وردي
    [Color(0xFFD2E8FF), Color(0xFF7FB3E8)], // سماوي
    [Color(0xFFE9DCFF), Color(0xFFB59AEB)], // بنفسجي
  ];
  const lightHues = [
    [Color(0xFFB8862F), Color(0xFF6E4C14)],
    [Color(0xFF17907F), Color(0xFF0B5A50)],
    [Color(0xFFC0634C), Color(0xFF7E3324)],
    [Color(0xFF3577B5), Color(0xFF1C4A75)],
    [Color(0xFF7957BD), Color(0xFF4A3380)],
  ];
  final i = (n - 1) % darkHues.length;
  return dark ? darkHues[i] : lightHues[i];
}

/// يلوّن [child] (نص أبيض) بتدرّج لون الاسم. [shift] (0..1) يحرّك لمعة على النص.
class NameGradient extends StatelessWidget {
  final List<Color> colors;
  final double shift;
  final Widget child;
  const NameGradient({super.key, required this.colors, this.shift = -1, required this.child});

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (r) {
        if (shift < 0) {
          return LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: colors,
          ).createShader(r);
        }
        // لمعة فاتحة تعبر النص من جهة لجهة.
        final c = -0.4 + 1.8 * shift;
        return LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [colors[1], colors[0], Color.lerp(colors[0], Colors.white, 0.65)!, colors[0], colors[1]],
          stops: [
            0,
            (c - 0.25).clamp(0.0, 1.0),
            c.clamp(0.0, 1.0),
            (c + 0.25).clamp(0.0, 1.0),
            1,
          ],
        ).createShader(r);
      },
      child: child,
    );
  }
}

/// زخرفة حول الاسم. [open] (0..1): حركة الانفتاح. [spin] (0..1): دوران النجمة
/// البطيء والتوهّج.
class NameMedallionPainter extends CustomPainter {
  final double open;
  final double spin;
  final List<Color> colors;
  final bool dark;
  NameMedallionPainter({required this.open, required this.spin, required this.colors, required this.dark});

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final o = Curves.easeOutCubic.transform(open.clamp(0.0, 1.0));
    final main = colors[1];
    final soft = colors[0];

    // توهّج داخلي يتنفّس.
    final breath = 0.5 + 0.5 * math.sin(spin * 2 * math.pi * 3);
    canvas.drawCircle(
      c,
      r * 0.7,
      Paint()
        ..shader = RadialGradient(colors: [
          main.withValues(alpha: (dark ? 0.26 : 0.16) * o * (0.75 + 0.25 * breath)),
          main.withValues(alpha: 0),
        ]).createShader(Rect.fromCircle(center: c, radius: r * 0.7)),
    );

    // الحلقة الخارجية: تنرسم وهي تنفتح (من فوق، باتجاه عقارب الساعة).
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..color = main.withValues(alpha: 0.9);
    canvas.drawArc(Rect.fromCircle(center: c, radius: r - 2), -math.pi / 2, 2 * math.pi * o, false, ring);
    canvas.drawArc(Rect.fromCircle(center: c, radius: r - 8), math.pi / 2, 2 * math.pi * o, false,
        ring..strokeWidth = 0.9..color = soft.withValues(alpha: 0.55));

    // حلقة نقاط تدور عكس النجمة.
    final dots = Paint()..color = soft.withValues(alpha: 0.75 * o);
    const nDots = 48;
    for (var i = 0; i < nDots; i++) {
      final a = 2 * math.pi * (i / nDots - spin * 0.25);
      final big = i % 6 == 0;
      canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * (r - 15), big ? 2.4 : 1.2, dots);
    }

    // نجمة ثمانية (مربّعان متقاطعان) تكبر وتدور ببطء.
    final starR = r * 0.8 * (0.55 + 0.45 * o);
    final rot = spin * 2 * math.pi / 8 + (1 - o) * math.pi / 3;
    final star = Path();
    for (var k = 0; k < 2; k++) {
      for (var i = 0; i < 4; i++) {
        final a = rot + k * math.pi / 4 + i * math.pi / 2;
        final p = c + Offset(math.cos(a), math.sin(a)) * starR;
        i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
      }
      star.close();
    }
    canvas.drawPath(
      star,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeJoin = StrokeJoin.round
        ..color = main.withValues(alpha: 0.7 * o),
    );
    // أوراق صغيرة عند رؤوس النجمة.
    final leaf = Paint()..color = soft.withValues(alpha: 0.9 * o);
    for (var i = 0; i < 8; i++) {
      final a = rot + i * math.pi / 4;
      final p = c + Offset(math.cos(a), math.sin(a)) * (starR + 7);
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(a + math.pi / 4);
      canvas.drawRect(const Rect.fromLTWH(-3, -3, 6, 6), leaf);
      canvas.restore();
    }

    // دائرة داخلية رفيعة حول الاسم.
    canvas.drawCircle(
      c,
      r * 0.6,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = (dark ? AyahColors.goldLight : AyahColors.goldDeep).withValues(alpha: 0.35 * o),
    );
  }

  @override
  bool shouldRepaint(covariant NameMedallionPainter old) =>
      old.open != open || old.spin != spin || old.colors != colors || old.dark != dark;
}
