// الشعار المتحرك والتفاعلي (شاشة الترحيب). الأعمدة الذهبية بترسم برمجيًا (13 عمودًا
// بنفس أطوال الشعار)، والكلمة "آية" صورة ثابتة فوقها (`assets/branding/logo_word.png`).
//
// السلاسة:
//  - الحركة الهادئة مجموع موجات جيبية (دوال ملساء بلا قفزات)، مش قيم عشوائية.
//  - كل عمود بيتبع هدفه بنابض مخمَّد بحرجية (سرعة + تسارع)، فما في توقف مفاجئ.
//  - الرسم كله بـ CustomPaint بيتحدّث بكل إطار بدون إعادة بناء للويدجت (setState).
//  - الحساب بالزمن الفعلي بين الإطارات، فالسرعة نفسها على 60 و120 هرتز.
//
// التفاعل: اللمس بيرفع الأعمدة تحت الإصبع وجيرانها (بتتبع الإصبع وهو بينسحب)،
// والنقرة بتطلق موجة بتنتشر للطرفين، مع اهتزاز خفيف.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'app_theme.dart';

/// أطوال الأعمدة (نسبة من أطولها)، نفس `tool/logo/make_logo.py`.
const List<double> kLogoBars = [0.14, 0.30, 0.55, 0.34, 0.72, 0.95, 1.00, 0.68, 0.46, 0.84, 0.60, 0.32, 0.16];

// هندسة الشعار بوحدة "عرض الموجة" (u): مقاسة من التصميم الأصلي.
const double _canvasW = 1.14;
const double _canvasH = 0.90;
const double _waveCy = 0.58;
const double _barMaxH = 788 / 1658;
const double _barWidthRatio = 0.651; // عرض العمود/الخطوة
const double _wordCy = _waveCy - 334 / 1658;
const double _wordW = 713 / 1658;
const double _wordH = 899 / 1658;

class AnimatedAyahLogo extends StatefulWidget {
  /// عرض المساحة كاملة (بالبكسل المنطقي).
  final double width;

  /// لو false بيتحرك لحاله بدون استجابة للمس.
  final bool interactive;

  /// بيشغّل حركة الدخول (الأعمدة بتطلع من الوسط للأطراف).
  final bool intro;

  const AnimatedAyahLogo({super.key, this.width = 280, this.interactive = true, this.intro = true});

  double get height => width * _canvasH / _canvasW;

  @override
  State<AnimatedAyahLogo> createState() => _AnimatedAyahLogoState();
}

class _AnimatedAyahLogoState extends State<AnimatedAyahLogo> with SingleTickerProviderStateMixin {
  late final _WaveSim _sim = _WaveSim(intro: widget.intro);
  late final Ticker _ticker = createTicker(_sim.step);
  final Map<int, double> _touches = {};
  int _lastBar = -1;
  Duration _lastHaptic = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _sim.dispose();
    super.dispose();
  }

  /// موضع الإصبع بمقياس الأعمدة (0 = العمود الأول، 12 = الأخير، يتجاوزهم بالأطراف).
  double _barPos(double dx) {
    final u = dx / widget.width * _canvasW;
    return (u - (_canvasW - 1) / 2) * kLogoBars.length - 0.5;
  }

  void _haptic(int bar) {
    if (bar == _lastBar) return;
    _lastBar = bar;
    final t = _sim.time;
    if ((t - _lastHaptic).inMilliseconds < 70) return;
    _lastHaptic = t;
    HapticFeedback.selectionClick();
  }

  void _down(PointerDownEvent e) {
    final x = _barPos(e.localPosition.dx);
    _touches[e.pointer] = x;
    _sim.setTouches(_touches.values);
    _sim.ripple(x);
    _lastBar = -1;
    _haptic(x.round());
  }

  void _move(PointerMoveEvent e) {
    if (!_touches.containsKey(e.pointer)) return;
    final x = _barPos(e.localPosition.dx);
    _touches[e.pointer] = x;
    _sim.setTouches(_touches.values);
    _haptic(x.round());
  }

  void _up(PointerEvent e) {
    _touches.remove(e.pointer);
    _sim.setTouches(_touches.values);
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.width;
    final h = widget.height;
    final u = w / _canvasW;
    Widget logo = SizedBox(
      width: w,
      height: h,
      child: RepaintBoundary(
        child: Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: _BarsPainter(_sim))),
            Positioned(
              left: w / 2 - _wordW * u / 2,
              top: _wordCy * u - _wordH * u / 2,
              width: _wordW * u,
              height: _wordH * u,
              child: ValueListenableBuilder<double>(
                valueListenable: _sim.wordIn,
                builder: (_, k, child) {
                  return Opacity(
                    opacity: k,
                    child: Transform.scale(scale: 0.86 + 0.14 * k, child: child),
                  );
                },
                child: Image.asset('assets/branding/logo_word.png',
                    fit: BoxFit.contain, filterQuality: FilterQuality.medium, gaplessPlayback: true),
              ),
            ),
          ],
        ),
      ),
    );
    if (widget.interactive) {
      logo = Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _down,
        onPointerMove: _move,
        onPointerUp: _up,
        onPointerCancel: _up,
        child: logo,
      );
    }
    return logo;
  }
}

/// محاكاة الأعمدة: الزمن، النوابض، اللمس، الموجات.
class _WaveSim extends ChangeNotifier {
  _WaveSim({required bool intro}) : _introOn = intro {
    final n = kLogoBars.length;
    h = List<double>.filled(n, 0);
    v = List<double>.filled(n, 0);
    if (!intro) {
      for (var i = 0; i < n; i++) {
        h[i] = kLogoBars[i];
      }
    }
  }

  static const _k = 150.0; // صلابة النابض
  static final _c = 2 * math.sqrt(_k) * 0.92; // تخميد (شبه حرج، فيه ارتداد خفيف جدًا)

  final bool _introOn;
  late final List<double> h; // الارتفاع الحالي (نسبة من الأقصى)
  late final List<double> v; // السرعة
  Duration time = Duration.zero;
  Duration _last = Duration.zero;
  double _touchS = 0; // قوة اللمس المنعّمة 0..1
  List<double> _touchX = const [];
  final List<_Ripple> _ripples = [];

  /// ظهور الكلمة (0..1)؛ بيتحدّث لحد ما يوصل 1 بس (بعدها ما في إعادة بناء).
  late final ValueNotifier<double> wordIn = ValueNotifier(_introOn ? 0.0 : 1.0);

  /// تدرّج ناعم 0..1 (easeOutCubic).
  static double _ease(double t) {
    final x = t.clamp(0.0, 1.0);
    return 1 - math.pow(1 - x, 3).toDouble();
  }

  @override
  void dispose() {
    wordIn.dispose();
    super.dispose();
  }

  void setTouches(Iterable<double> xs) => _touchX = List.of(xs);

  void ripple(double x) {
    _ripples.add(_Ripple(x, time));
    if (_ripples.length > 6) _ripples.removeAt(0);
  }

  void step(Duration elapsed) {
    var dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    time = elapsed;
    if (dt <= 0) return;
    dt = math.min(dt, 1 / 20); // بعد توقف طويل ما بنقفز
    final t = elapsed.inMicroseconds / 1e6;
    final n = kLogoBars.length;
    if (wordIn.value < 1) wordIn.value = _ease((t - 0.25) / 0.8);

    // قوة اللمس بتقترب من هدفها بنعومة (دخول أسرع من الخروج).
    final touchTarget = _touchX.isEmpty ? 0.0 : 1.0;
    final rate = touchTarget > _touchS ? 12.0 : 4.5;
    _touchS += (touchTarget - _touchS) * (1 - math.exp(-rate * dt));

    _ripples.removeWhere((r) => (t - r.t0.inMicroseconds / 1e6) > 2.2);

    // خطوات صغيرة للتكامل (ثابتة عدديًا حتى مع إطار طويل).
    final steps = (dt / (1 / 120)).ceil().clamp(1, 6);
    final sdt = dt / steps;
    for (var s = 0; s < steps; s++) {
      final ts = t - dt + sdt * (s + 1);
      for (var i = 0; i < n; i++) {
        final target = _target(i, ts);
        final a = _k * (target - h[i]) - _c * v[i];
        v[i] += a * sdt;
        h[i] += v[i] * sdt;
        if (h[i] < 0) {
          h[i] = 0;
          v[i] = 0;
        }
      }
    }
    notifyListeners();
  }

  double _target(int i, double t) {
    final base = kLogoBars[i];
    // الحركة الهادئة: موجتان جيبيتان بسرعتين وأطوار مختلفة، فيها انتقال بين الأعمدة.
    final w1 = math.sin(2 * math.pi * t / 2.9 + i * 0.62);
    final w2 = math.sin(2 * math.pi * t / 1.7 - i * 1.10 + 1.3);
    final wob = 0.5 + 0.5 * (0.65 * w1 + 0.35 * w2);
    final env = 0.80 + 0.20 * math.sin(2 * math.pi * t / 5.3);
    var target = base * (0.30 + 0.70 * (wob * env).clamp(0.0, 1.0));

    // اللمس: الأعمدة قرب الإصبع بترتفع (توزيع غاوسي) ومعها اهتزاز خفيف.
    if (_touchS > 0.001) {
      var g = 0.0;
      for (final x in _touchX) {
        final d = (i - x) / 1.7;
        g = math.max(g, math.exp(-d * d));
      }
      final up = base * 1.12 + 0.10;
      final jitter = 0.05 * math.sin(t * 11 + i * 1.3);
      target += _touchS * g * (up + jitter - target);
    }

    // الموجات (النقرات): حلقة بتنتشر للطرفين وبتخفت.
    for (final r in _ripples) {
      final tau = t - r.t0.inMicroseconds / 1e6;
      if (tau < 0) continue;
      final d = ((i - r.x).abs() - tau * 9.0) / 1.3;
      target += (0.22 + 0.5 * base) * math.exp(-d * d) * math.exp(-tau * 1.5);
    }

    // الدخول: الأعمدة بتطلع من الوسط للأطراف.
    if (_introOn) {
      final dist = (i - 6).abs() / 6;
      target *= _ease((t / 1.0) * 1.6 - dist * 0.6);
    }
    return target.clamp(0.0, 1.18).toDouble();
  }
}

class _Ripple {
  final double x;
  final Duration t0;
  _Ripple(this.x, this.t0);
}

class _BarsPainter extends CustomPainter {
  final _WaveSim sim;
  _BarsPainter(this.sim) : super(repaint: sim);

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / _canvasW;
    final n = kLogoBars.length;
    final pitch = u / n;
    final bw = pitch * _barWidthRatio;
    final x0 = (size.width - u) / 2;
    final cy = _waveCy * u;
    final path = Path();
    var avg = 0.0;
    for (var i = 0; i < n; i++) {
      final hh = math.max(bw, sim.h[i] * _barMaxH * u);
      avg += sim.h[i] / n;
      final cx = x0 + pitch * (i + 0.5);
      path.addRRect(RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, cy), width: bw, height: hh),
        Radius.circular(bw / 2),
      ));
    }
    final box = Rect.fromLTWH(x0, cy - _barMaxH * u * 0.6, u, _barMaxH * u * 1.2);

    // توهّج ذهبي ناعم تحت الأعمدة (شدته بتتبع ارتفاعها).
    canvas.drawPath(
      path,
      Paint()
        ..color = AyahColors.gold.withValues(alpha: (0.22 + 0.42 * avg).clamp(0.0, 0.7).toDouble())
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, u * 0.035),
    );
    // الأعمدة: تدرّج ذهبي عمودي (نفس ألوان الشعار).
    canvas.drawPath(
      path,
      Paint()
        ..isAntiAlias = true
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFAE8AA), Color(0xFFDEB65C), Color(0xFFA6762A)],
        ).createShader(box),
    );
  }

  @override
  bool shouldRepaint(covariant _BarsPainter old) => old.sim != sim;
}
