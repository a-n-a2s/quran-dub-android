// تبديل الوضع الليلي/النهاري بسلاسة (طلب أنس 2026-12-01).
//
// كان التبديل يعيد بناء الثيم كاملًا ويمزج كل الألوان بكل إطار (200ms)، وبعض
// الألوان تقفز في منتصف الحركة (القيم المبنية على `dark`)، فيبدو متقطّعًا.
// الآن (مثل تيليجرام): نلتقط صورة للشاشة الحالية، نبدّل الثيم مرة واحدة تحت
// الصورة، ثم تتّسع دائرة من زر التبديل تكشف الثيم الجديد. الحركة كلها رسم صورة
// مقصوصة (على كرت الشاشة)، بلا إعادة بناء أو تخطيط بكل إطار، فتبقى ناعمة.
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import 'app_theme.dart';

class ThemeReveal extends StatefulWidget {
  final Widget child;
  const ThemeReveal({super.key, required this.child});

  /// يبدّل الثيم بـ [apply] بحركة دائرة تبدأ من مركز الويدجت [from] (زر التبديل).
  /// لو لم يوجد [ThemeReveal] فوقه (الاختبارات مثلًا) يبدّل فورًا.
  static Future<void> run(BuildContext from, VoidCallback apply) async {
    final st = from.findAncestorStateOfType<_ThemeRevealState>();
    if (st == null) {
      apply();
      return;
    }
    Offset? origin;
    final box = from.findRenderObject();
    if (box is RenderBox && box.hasSize) origin = box.localToGlobal(box.size.center(Offset.zero));
    await st._run(origin, apply);
  }

  @override
  State<ThemeReveal> createState() => _ThemeRevealState();
}

class _ThemeRevealState extends State<ThemeReveal> with SingleTickerProviderStateMixin {
  final GlobalKey _boundary = GlobalKey();
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 620))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) _clear();
    });
  ui.Image? _image;
  Offset _center = Offset.zero;
  double _maxR = 0;
  bool _capturing = false;

  @override
  void dispose() {
    _c.dispose();
    _image?.dispose();
    super.dispose();
  }

  void _clear() {
    final img = _image;
    if (img == null) return;
    setState(() => _image = null);
    // نحرّر الصورة بعد أن يُرسم الإطار الذي لم يعد يستعملها.
    SchedulerBinding.instance.addPostFrameCallback((_) => img.dispose());
  }

  Future<void> _run(Offset? globalOrigin, VoidCallback apply) async {
    // ضغطة ثانية أثناء الالتقاط: نبدّل بلا حركة (لا نلتقط مرتين).
    if (_capturing) {
      apply();
      return;
    }
    if (_c.isAnimating) {
      _c.stop();
      _clear();
    }
    final ro = _boundary.currentContext?.findRenderObject();
    if (ro is! RenderRepaintBoundary || !ro.hasSize || MediaQuery.disableAnimationsOf(context)) {
      apply();
      return;
    }
    final dpr = MediaQuery.devicePixelRatioOf(context);
    _capturing = true;
    ui.Image img;
    try {
      img = await ro.toImage(pixelRatio: dpr).timeout(const Duration(milliseconds: 300));
    } catch (_) {
      _capturing = false;
      apply();
      return;
    }
    _capturing = false;
    if (!mounted) {
      img.dispose();
      apply();
      return;
    }
    final size = ro.size;
    final c = globalOrigin == null ? size.center(Offset.zero) : ro.globalToLocal(globalOrigin);
    var maxR = 0.0;
    for (final corner in [Offset.zero, Offset(size.width, 0), Offset(0, size.height), Offset(size.width, size.height)]) {
      maxR = math.max(maxR, (corner - c).distance);
    }
    setState(() {
      _image = img;
      _center = c;
      _maxR = maxR;
    });
    _c.value = 0;
    // الصورة القديمة تغطي الشاشة الآن؛ نبدّل الثيم تحتها، ونبدأ الحركة بعد أن
    // يُرسم إطار التبديل (الثقيل)، فلا يضيع أول الحركة.
    apply();
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted && _image == img) _c.forward(from: 0);
    });
  }

  @override
  Widget build(BuildContext context) {
    final img = _image;
    return Stack(
      alignment: Alignment.topLeft,
      fit: StackFit.expand,
      textDirection: TextDirection.ltr,
      children: [
        RepaintBoundary(key: _boundary, child: widget.child),
        if (img != null)
          Positioned.fill(
            key: const ValueKey('theme-reveal-overlay'),
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _c,
                builder: (_, __) => CustomPaint(
                  painter: _RevealPainter(
                    image: img,
                    center: _center,
                    radius: _maxR * Curves.easeInOutCubic.transform(_c.value),
                    t: _c.value,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// يرسم صورة الشاشة القديمة **خارج** الدائرة، فيظهر الثيم الجديد داخلها، مع حافة
/// ذهبية ناعمة على محيط الدائرة.
class _RevealPainter extends CustomPainter {
  final ui.Image image;
  final Offset center;
  final double radius;
  final double t;
  _RevealPainter({required this.image, required this.center, required this.radius, required this.t});

  @override
  void paint(Canvas canvas, Size size) {
    final hole = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addOval(Rect.fromCircle(center: center, radius: radius));
    canvas.save();
    canvas.clipPath(hole);
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.low,
    );
    canvas.restore();
    if (radius > 1) {
      final fade = (1 - t).clamp(0.0, 1.0);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = AyahColors.gold.withValues(alpha: 0.55 * fade)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RevealPainter old) =>
      old.radius != radius || old.image != image || old.center != center || old.t != t;
}
