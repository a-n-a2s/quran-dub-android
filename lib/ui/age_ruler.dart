// اختيار العمر بمسطرة تنسحب (يوم 11، وأُعيد بناؤها 2026-12-01 لأجل السلاسة):
// مسطرة أفقية تلتصق بالرقم في الوسط، وهزّة خفيفة مع كل رقم. ذهبي على زمردي.
//
// لماذا أُعيدت: النسخة الأولى كانت ListWheelScrollView مدوّرًا (ويدجت وتحويل لكل
// شرطة)، تحت ShaderMask يعيد رسم طبقة كاملة بكل إطار، وكل رقم جديد كان يعيد بناء
// شاشة الترحيب كلها. فكان السحب ثقيلًا ويتقطّع.
//
// الآن: رسّام واحد (CustomPainter) يرسم الشرطات الظاهرة فقط من موضع عشري واحد،
// ويُعاد **رسمه فقط** بكل إطار (لا بناء ولا تخطيط)، داخل RepaintBoundary خاص.
// التلاشي على الأطراف بشفافية كل شرطة (بلا طبقة إضافية). الفيزياء: السحب يتبع
// الإصبع بالضبط، والرمية تتباطأ بالاحتكاك وتنتهي **على رقم صحيح** مباشرة (بلا
// قفزة تصحيح في آخرها).
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import 'app_theme.dart';
import '../l10n/strings.dart';

/// مسطرة أرقام أفقية. الأرقام تكبر نحو اليمين دائمًا (حتى في الواجهة العربية، مثل
/// المسطرة الحقيقية).
class AgeRulerPicker extends StatefulWidget {
  final int min;
  final int max;
  final int value;

  /// يُستدعى مع كل رقم جديد أثناء الحركة (خفيف: لعرض الرقم فقط).
  final ValueChanged<int> onChanged;

  /// يُستدعى مرة واحدة حين تستقر المسطرة على رقم (لحفظ القيمة).
  final ValueChanged<int>? onSettled;

  /// المسافة بين شرطتين (بكسل منطقي).
  final double spacing;
  final double height;

  const AgeRulerPicker({
    super.key,
    required this.min,
    required this.max,
    required this.value,
    required this.onChanged,
    this.onSettled,
    this.spacing = 16,
    this.height = 96,
  }) : assert(max > min);

  @override
  State<AgeRulerPicker> createState() => _AgeRulerPickerState();
}

class _AgeRulerPickerState extends State<AgeRulerPicker> with SingleTickerProviderStateMixin {
  /// الموضع الحالي بوحدة "الرقم" (27.4 = بين 27 و28). غير محدود ليتسع للمطّ عند الطرفين.
  late final AnimationController _pos =
      AnimationController.unbounded(vsync: this, value: _clamp(widget.value).toDouble())
        ..addListener(_onMove)
        ..addStatusListener(_onStatus);
  late int _current = _clamp(widget.value);
  bool _dragging = false;

  int _clamp(int v) => v.clamp(widget.min, widget.max);

  @override
  void didUpdateWidget(covariant AgeRulerPicker old) {
    super.didUpdateWidget(old);
    final v = _clamp(widget.value);
    // تغيّر من الخارج (المستخدم كتب الرقم): المسطرة تذهب إليه بنعومة.
    if (v != _current && !_dragging && !_pos.isAnimating) _animateTo(v);
  }

  @override
  void dispose() {
    _pos.dispose();
    super.dispose();
  }

  void _onMove() {
    final v = _clamp(_pos.value.round());
    if (v == _current) return;
    _current = v;
    HapticFeedback.selectionClick();
    widget.onChanged(v);
  }

  void _onStatus(AnimationStatus s) {
    if (!_dragging && !_pos.isAnimating) widget.onSettled?.call(_current);
  }

  // ── السحب ──

  void _onDragStart(DragStartDetails d) {
    _pos.stop();
    _dragging = true;
  }

  void _onDragUpdate(DragUpdateDetails d) {
    var delta = -d.delta.dx / widget.spacing;
    final x = _pos.value;
    // بعد الطرفين: مقاومة (مطّ) بدل التوقف المفاجئ.
    if ((x <= widget.min && delta < 0) || (x >= widget.max && delta > 0)) {
      final over = x < widget.min ? widget.min - x : x - widget.max;
      delta *= 0.5 / (1 + over);
    }
    _pos.value = x + delta;
  }

  void _onDragEnd(DragEndDetails d) {
    _dragging = false;
    _fling(-d.velocity.pixelsPerSecond.dx / widget.spacing);
  }

  void _onDragCancel() {
    _dragging = false;
    _fling(0);
  }

  /// احتكاك (رقم/ثانية تتناقص أُسّيًا). 0.12 قريب من إحساس قوائم أندرويد.
  static const double _drag = 0.12;

  void _fling(double v) {
    final x = _pos.value;
    final min = widget.min.toDouble(), max = widget.max.toDouble();
    if (v.abs() < 1.5 || x < min || x > max) {
      _springTo(_clampD(x.roundToDouble()), v);
      return;
    }
    final free = FrictionSimulation(_drag, x, v);
    final target = _clampD(free.finalX.roundToDouble());
    final dir = v.sign;
    // الاحتكاك ينتهي تمامًا على الرقم (بسرعة صغيرة) ثم نابض خفيف يثبّته.
    if ((target - x) * dir > 0.5) {
      final sim = FrictionSimulation.through(x, target, v, dir * 0.8);
      _pos.animateWith(_Then(sim, (end, vel) => _springSim(end, target, vel)));
    } else {
      _springTo(target, v);
    }
  }

  double _clampD(double v) => v.clamp(widget.min.toDouble(), widget.max.toDouble());

  static final SpringDescription _spring = SpringDescription.withDampingRatio(mass: 1, stiffness: 220, ratio: 1);

  Simulation _springSim(double from, double to, double v) =>
      SpringSimulation(_spring, from, to, v, tolerance: const Tolerance(distance: 0.002, velocity: 0.02));

  void _springTo(double target, double v) => _pos.animateWith(_springSim(_pos.value, target, v));

  void _animateTo(int v) => _pos.animateTo(v.toDouble(),
      duration: Duration(milliseconds: (220 + 18 * (v - _pos.value).abs()).clamp(220, 650).round()),
      curve: Curves.easeOutCubic);

  void _onTapUp(TapUpDetails d, double width) {
    final dx = d.localPosition.dx - width / 2;
    _animateTo(_clamp((_pos.value + dx / widget.spacing).round()));
  }

  void _step(int by) => _animateTo(_clamp(_current + by));

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return Semantics(
      label: context.tr('onb.ageLabel'),
      value: '$_current',
      increasedValue: '${_clamp(_current + 1)}',
      decreasedValue: '${_clamp(_current - 1)}',
      onIncrease: () => _step(1),
      onDecrease: () => _step(-1),
      child: SizedBox(
        height: widget.height,
        child: LayoutBuilder(
          builder: (context, box) => RawGestureDetector(
            behavior: HitTestBehavior.opaque,
            gestures: {
              HorizontalDragGestureRecognizer: GestureRecognizerFactoryWithHandlers<HorizontalDragGestureRecognizer>(
                () => HorizontalDragGestureRecognizer(),
                (r) => r
                  ..onStart = _onDragStart
                  ..onUpdate = _onDragUpdate
                  ..onEnd = _onDragEnd
                  ..onCancel = _onDragCancel,
              ),
              TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                () => TapGestureRecognizer(),
                (r) => r..onTapUp = (d) => _onTapUp(d, box.maxWidth),
              ),
            },
            child: RepaintBoundary(
              child: CustomPaint(
                size: Size(box.maxWidth, widget.height),
                painter: _RulerPainter(
                  pos: _pos,
                  min: widget.min,
                  max: widget.max,
                  spacing: widget.spacing,
                  text: p.text,
                  muted: p.textMuted,
                  digits: AppStrings.of(context).digits,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// محاكاة تتبعها أخرى عند انتهائها (الاحتكاك ثم النابض) بلا انقطاع في الحركة.
class _Then extends Simulation {
  final Simulation first;
  final Simulation Function(double end, double velocity) next;
  Simulation? _second;
  double _t0 = 0;
  _Then(this.first, this.next);

  Simulation? _secondAt(double t) {
    if (_second == null && first.isDone(t)) {
      _t0 = t;
      _second = next(first.x(t), first.dx(t));
    }
    return _second;
  }

  @override
  double x(double t) {
    final s = _secondAt(t);
    return s == null ? first.x(t) : s.x(t - _t0);
  }

  @override
  double dx(double t) {
    final s = _secondAt(t);
    return s == null ? first.dx(t) : s.dx(t - _t0);
  }

  @override
  bool isDone(double t) {
    final s = _secondAt(t);
    return s != null && s.isDone(t - _t0);
  }
}

class _RulerPainter extends CustomPainter {
  final Animation<double> pos;
  final int min;
  final int max;
  final double spacing;
  final Color text;
  final Color muted;
  final String Function(String) digits;

  _RulerPainter({
    required this.pos,
    required this.min,
    required this.max,
    required this.spacing,
    required this.text,
    required this.muted,
    required this.digits,
  }) : super(repaint: pos);

  // نصوص الأرقام (كل عشرة) جاهزة مرة واحدة لكل لون، لا تخطيط نص بكل إطار.
  final Map<String, TextPainter> _labels = {};

  TextPainter _label(int v, Color c) {
    final k = '$v|${c.toARGB32()}';
    return _labels.putIfAbsent(
        k,
        () => TextPainter(
              text: TextSpan(
                text: digits('$v'),
                style: TextStyle(fontFamily: kUiFont, fontSize: 13, fontWeight: FontWeight.w600, color: c),
              ),
              textDirection: TextDirection.ltr,
            )..layout());
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final cx = w / 2;
    final x = pos.value;
    final cur = x.round().clamp(min, max);
    final half = (cx / spacing).ceil() + 1;
    final first = math.max(min, x.floor() - half), last = math.min(max, x.ceil() + half);
    final line = Paint()..strokeCap = StrokeCap.round;
    for (var v = first; v <= last; v++) {
      final px = cx + (v - x) * spacing;
      // التلاشي على الأطراف (0 عند الحافة، 1 من ربع العرض نحو الوسط).
      final edge = (math.min(px, w - px) / (w * 0.22)).clamp(0.0, 1.0);
      if (edge <= 0) continue;
      final major = v % 10 == 0;
      final mid = !major && v % 5 == 0;
      final th = major ? h * 0.46 : (mid ? h * 0.34 : h * 0.22);
      final d = (v - x).abs();
      final base = v == cur
          ? AyahColors.gold
          : (d <= 2.5 ? text.withValues(alpha: 0.75) : muted.withValues(alpha: 0.6));
      final c = base.withValues(alpha: base.a * edge);
      line
        ..color = c
        ..strokeWidth = major ? 2.4 : 1.6;
      canvas.drawLine(Offset(px, h - 1), Offset(px, h - th), line);
      if (major) {
        // الشفافية بدرجات عُشرية، فيبقى عدد النصوص الجاهزة صغيرًا (بلا طبقة إضافية).
        final tp = _label(v, base.withValues(alpha: base.a * (edge * 10).round() / 10));
        tp.paint(canvas, Offset(px - tp.width / 2, h - th - 6 - tp.height));
      }
    }
    // مؤشر الوسط الذهبي.
    final ih = h * 0.62;
    final r = RRect.fromRectAndRadius(Rect.fromLTWH(cx - 2, h - ih, 4, ih), const Radius.circular(3));
    canvas.drawRRect(
        r,
        Paint()
          ..color = AyahColors.gold.withValues(alpha: 0.5)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    canvas.drawRRect(r, Paint()..shader = AyahColors.goldVertical.createShader(r.outerRect));
  }

  @override
  bool shouldRepaint(covariant _RulerPainter old) =>
      old.min != min || old.max != max || old.spacing != spacing || old.text != text || old.muted != muted;
}
