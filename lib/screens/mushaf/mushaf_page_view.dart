// صفحة مصحف وحدة (يوم 11): إطار مزخرف ذهبي، رأس (اسم السورة والجزء)، رقم الصفحة
// تحت، وعنوان السورة والبسملة ببداية كل سورة. الآيات ورا بعض بنص مضبوط على
// الطرفين بخط مصحف المدينة (KFGQPC)، ورقم الآية بعلامة نهاية الآية زي المصحف.
// الكبسة على آية: بتتلوّن بحركة ناعمة وبتبلّغ الشاشة (لوحة الخيارات).
//
// حجم الخط بيتحسب **مرة وحدة لكل صفحة وحجم** عشان الصفحة كلها تتسع بدون تمرير،
// وبيتخزّن بكاش (`MushafFit`). القارئ بيجهّز الصفحات القادمة مسبقًا بأوقات الفراغ،
// فالتقليب لصفحة جديدة ما بيحسب شي لحظة الظهور.
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../mushaf/mushaf_data.dart';
import '../../mushaf/mushaf_repository.dart';
import '../../overlay/ayah_font.dart';
import '../../ui/app_theme.dart';
import 'mushaf_fit.dart';

const String kMushafFont = kMushafFontFamily;

/// ألوان الورقة حسب الوضع.
class MushafColors {
  final Color paper;
  final Color paperEdge;
  final Color ink;
  final Color frame;
  final Color muted;
  final Color highlight;
  const MushafColors(this.paper, this.paperEdge, this.ink, this.frame, this.muted, this.highlight);

  static MushafColors of(BuildContext context) => AyahPalette.of(context).dark
      ? const MushafColors(Color(0xFF0B2A20), Color(0xFF07201A), Color(0xFFF6EEDA), AyahColors.gold,
          Color(0xFFBFB49A), Color(0xFFDDB45C))
      : const MushafColors(Color(0xFFFFFAEC), Color(0xFFF3E7C6), Color(0xFF1E1A12), AyahColors.goldDeep,
          Color(0xFF7A6A48), Color(0xFFDDB45C));
}

/// اختيار آية بالصفحة.
typedef AyahTap = void Function(MushafAyah ayah);

class MushafPageView extends StatefulWidget {
  final MushafIndex index;
  final int pageNumber;
  final ({int surah, int ayah})? selected;
  final AyahTap? onAyahTap;

  /// حجم الخط الذي اختاره القارئ بزرّي التكبير ([MushafZoom]). 0 = الصفحة كاملة.
  final double zoomSize;

  /// حشوة حول الورقة **داخل** منطقة السحب، فالسحب للأعلى والأسفل يعمل من أي مكان
  /// حول الصفحة أيضًا.
  final EdgeInsets padding;

  const MushafPageView({
    super.key,
    required this.index,
    required this.pageNumber,
    this.selected,
    this.onAyahTap,
    this.zoomSize = 0,
    this.padding = EdgeInsets.zero,
  });

  /// مقاس منطقة النص داخل الصفحة لصفحة مساحتها [w]×[h] (نفس حسابات `build`)،
  /// عشان القارئ يجهّز حجم الخط مسبقًا بنفس مفتاح الكاش.
  static ({double w, double h}) fitBox(double w, double h) {
    final frame = math.max(10.0, w * 0.035);
    final head = math.max(26.0, h * 0.045);
    return (w: w - frame * 2 - w * 0.05, h: h - frame * 2 - head * 2 - h * 0.02);
  }

  @override
  State<MushafPageView> createState() => _MushafPageViewState();
}

class _MushafPageViewState extends State<MushafPageView> with TickerProviderStateMixin {
  final Map<String, TapGestureRecognizer> _taps = {};
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 380));

  /// حركة التكبير: بعد إعادة التفاف النص بالحجم الجديد، نبدأ من مقياس يساوي
  /// الحجم القديم ÷ الجديد ونصل إلى 1 (تحويل على كرت الشاشة فقط، بلا إعادة تخطيط
  /// بكل إطار)، فيبدو النص وكأنه يكبر بنعومة.
  late final AnimationController _zoom =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 300), value: 1);
  double _zoomFrom = 1;
  double? _lastFit;
  final _AnchoredScrollController _scroll = _AnchoredScrollController();

  @override
  void initState() {
    super.initState();
    if (widget.selected != null) _pulse.forward(from: 0);
  }

  @override
  void didUpdateWidget(covariant MushafPageView old) {
    super.didUpdateWidget(old);
    if (widget.selected != old.selected) {
      if (widget.selected != null) {
        _pulse.forward(from: 0);
      } else {
        _pulse.reverse();
      }
    }
    final fit = _lastFit;
    if (old.zoomSize != widget.zoomSize && fit != null) {
      final from = MushafZoom.effective(fit, old.zoomSize);
      final to = MushafZoom.effective(fit, widget.zoomSize);
      if ((from - to).abs() > 0.01) {
        // نُبقي ما في منتصف الشاشة في منتصفها بعد إعادة الالتفاف.
        if (_scroll.hasClients) {
          final pos = _scroll.position;
          final total = pos.maxScrollExtent + pos.viewportDimension;
          if (total > 0) _scroll.pendingFraction = (pos.pixels + pos.viewportDimension / 2) / total;
        }
        _zoomFrom = from / to;
        _zoom.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    for (final t in _taps.values) {
      t.dispose();
    }
    _pulse.dispose();
    _zoom.dispose();
    _scroll.dispose();
    super.dispose();
  }

  TapGestureRecognizer _tapFor(MushafAyah a) => _taps.putIfAbsent(
      a.ref,
      () => TapGestureRecognizer()
        ..onTap = () {
          widget.onAyahTap?.call(a);
        });

  @override
  Widget build(BuildContext context) {
    final c = MushafColors.of(context);
    final page = widget.index.page(widget.pageNumber);
    final surah = widget.index.surah(page.surah);
    return LayoutBuilder(builder: (context, box) {
      final pad = widget.padding;
      final w = box.maxWidth - pad.horizontal, h = box.maxHeight - pad.vertical;
      // هوامش الإطار.
      final frame = math.max(10.0, w * 0.035);
      final head = math.max(26.0, h * 0.045);
      final fit = MushafPageView.fitBox(w, h);
      final fitSize = MushafFit.sizeFor(widget.index, page.number, fit.w, fit.h);
      _lastFit = fitSize;
      final size = MushafZoom.effective(fitSize, widget.zoomSize);
      final zoomed = MushafZoom.isZoomed(fitSize, widget.zoomSize);
      final paper = Container(
        decoration: BoxDecoration(
          color: c.paper,
          borderRadius: BorderRadius.circular(14),
          boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 18, offset: Offset(0, 6))],
          gradient: RadialGradient(
            colors: [c.paper, c.paperEdge],
            radius: 1.1,
          ),
        ),
        child: CustomPaint(
          painter: _FramePainter(c.frame, frame),
          child: Padding(
            padding: EdgeInsets.fromLTRB(frame + w * 0.025, frame, frame + w * 0.025, frame),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: head,
                  child: Row(
                    children: [
                      Text(surah.fullName,
                          style: TextStyle(fontFamily: kMushafFont, fontSize: head * 0.5, color: c.frame, height: 1.2)),
                      const Spacer(),
                      Text('الجزء ${toArabicIndic(page.juz)}',
                          style: TextStyle(fontFamily: 'Amiri', fontSize: head * 0.46, color: c.frame, height: 1.2)),
                    ],
                  ),
                ),
                // منطقة النص: بالصفحة الكاملة بارتفاع ثابت والنص بوسطها، وبعد التكبير
                // تطول مع النص.
                ConstrainedBox(
                  constraints: BoxConstraints(minHeight: math.max(0, h - frame * 2 - head * 2)),
                  child: Center(
                    child: AnimatedBuilder(
                      animation: _pulse,
                      builder: (_, __) => _content(context, page, c, size),
                    ),
                  ),
                ),
                SizedBox(
                  height: head,
                  child: Center(child: _PageNumber(page.number, c.frame, head)),
                ),
              ],
            ),
          ),
        ),
      );
      // الصفحة كلها داخل منطقة سحب عمودية: بعد التكبير تنسحب للأعلى والأسفل من أي
      // مكان (والسحب الأفقي يبقى لتقليب الصفحات). بالصفحة الكاملة لا يوجد ما يُسحب،
      // إلا لو كان خط النظام مكبّرًا أو القياس أخطأ ببكسلات، فتنسحب بدل أن تُقص.
      final scroller = SingleChildScrollView(
        controller: _scroll,
        padding: pad,
        physics: zoomed
            ? const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics())
            : const ClampingScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: h),
          child: RepaintBoundary(child: paper),
        ),
      );
      return AnimatedBuilder(
        animation: _zoom,
        child: scroller,
        builder: (_, child) {
          if (_zoom.value >= 1) return child!;
          final t = Curves.easeOutCubic.transform(_zoom.value);
          return Transform.scale(scale: _zoomFrom + (1 - _zoomFrom) * t, child: child);
        },
      );
    });
  }

  Widget _content(BuildContext context, MushafPage page, MushafColors c, double size) {
    final blocks = page.blocks(widget.index.surah);
    final texts = MushafRepository.instance.preparedTexts(page);
    final textOf = <String, String>{
      for (var i = 0; i < page.ayahs.length; i++) page.ayahs[i].ref: texts[i],
    };
    final sel = widget.selected;
    final t = Curves.easeOut.transform(_pulse.value);
    final children = <Widget>[];
    for (final b in blocks) {
      switch (b) {
        case final SurahHeaderBlock hb:
          children.add(_SurahBanner(name: hb.surah.fullName, size: size, color: c.frame, ink: c.ink));
          if (hb.showBasmala) {
            children.add(Padding(
              padding: EdgeInsets.only(bottom: size * 0.2),
              child: Text(AyahFont.kfgqpcHafs.prepare(kBasmala),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: kMushafFont, fontSize: size, height: 1.9, color: c.ink)),
            ));
          }
        case final AyahRunBlock rb:
          children.add(Text.rich(
            TextSpan(children: [
              for (final a in rb.ayahs)
                _ayahSpan(a, textOf[a.ref]!, size, c,
                    selected: sel != null && sel.surah == a.surah && sel.ayah == a.ayah, t: t),
            ]),
            textAlign: rb.ayahs.length == 1 && rb.ayahs.first.text.length < 40 ? TextAlign.center : TextAlign.justify,
            textDirection: TextDirection.rtl,
          ));
      }
    }
    return MediaQuery.withNoTextScaling(
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
  }

  TextSpan _ayahSpan(MushafAyah a, String text, double size, MushafColors c,
      {required bool selected, required double t}) {
    final bg = selected ? (Paint()..color = c.highlight.withValues(alpha: 0.32 * t)) : null;
    return TextSpan(
      text: '$text ${AyahFont.kfgqpcHafs.ayahNumberMark(a.ayah)} ',
      recognizer: _tapFor(a),
      style: TextStyle(
        fontFamily: kMushafFont,
        fontSize: size,
        height: 1.95,
        color: selected ? Color.lerp(c.ink, c.frame, 0.35 * t) : c.ink,
        background: bg,
      ),
    );
  }
}

/// متحكّم سحب يُبقي موضع القراءة عند تغيّر طول الصفحة (التكبير/التصغير): يصحّح
/// الموضع **أثناء التخطيط** نفسه (لا بعد رسم الإطار)، فلا يقفز النص ولو لإطار واحد.
class _AnchoredScrollController extends ScrollController {
  /// موضع منتصف الشاشة كنسبة من طول الصفحة كلها، يُطبَّق مع أول تخطيط جديد.
  double? pendingFraction;

  @override
  ScrollPosition createScrollPosition(ScrollPhysics physics, ScrollContext context, ScrollPosition? oldPosition) =>
      _AnchoredPosition(this, physics: physics, context: context, oldPosition: oldPosition);
}

class _AnchoredPosition extends ScrollPositionWithSingleContext {
  final _AnchoredScrollController owner;
  _AnchoredPosition(this.owner, {required super.physics, required super.context, super.oldPosition});

  @override
  bool applyContentDimensions(double minScrollExtent, double maxScrollExtent) {
    final f = owner.pendingFraction;
    if (f != null && hasViewportDimension) {
      owner.pendingFraction = null;
      final vp = viewportDimension;
      final target = f * (maxScrollExtent + vp) - vp / 2;
      correctPixels(target.clamp(minScrollExtent, math.max(minScrollExtent, maxScrollExtent)).toDouble());
    }
    return super.applyContentDimensions(minScrollExtent, maxScrollExtent);
  }
}

class _SurahBanner extends StatelessWidget {
  final String name;
  final double size;
  final Color color;
  final Color ink;
  const _SurahBanner({required this.name, required this.size, required this.color, required this.ink});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: size * 2.3,
      margin: EdgeInsets.only(top: size * 0.15, bottom: size * 0.25),
      child: CustomPaint(
        painter: _BannerPainter(color),
        child: Center(
          child: Text(name,
              style: TextStyle(fontFamily: kMushafFont, fontSize: size * 0.95, height: 1.3, color: ink)),
        ),
      ),
    );
  }
}

class _PageNumber extends StatelessWidget {
  final int n;
  final Color color;
  final double h;
  const _PageNumber(this.n, this.color, this.h);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: h * 0.5),
      decoration: BoxDecoration(
        border: Border.all(color: color.withValues(alpha: 0.7), width: 1),
        borderRadius: BorderRadius.circular(h),
      ),
      child: Text(toArabicIndic(n),
          style: TextStyle(fontFamily: 'Amiri', fontSize: h * 0.5, color: color, height: 1.3)),
    );
  }
}

/// إطار الصفحة: خطين ذهبيين وزخارف نجمة ثمانية بالزوايا ومعيّن بنص كل ضلع.
class _FramePainter extends CustomPainter {
  final Color color;
  final double inset;
  _FramePainter(this.color, this.inset);

  void _star(Canvas canvas, Offset c, double r, Paint fill, Paint stroke) {
    final path = Path();
    for (var i = 0; i < 16; i++) {
      final rr = i.isEven ? r : r * 0.55;
      final a = math.pi / 8 * i - math.pi / 2;
      final p = c + Offset(math.cos(a) * rr, math.sin(a) * rr);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    path.close();
    canvas.drawPath(path, fill);
    canvas.drawPath(path, stroke);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final o = inset * 0.45;
    final outer = RRect.fromRectAndRadius(Rect.fromLTWH(o, o, size.width - o * 2, size.height - o * 2),
        Radius.circular(inset * 0.5));
    final inner = outer.deflate(inset * 0.28);
    final thick = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.6, inset * 0.13);
    final thin = Paint()
      ..color = color.withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    canvas.drawRRect(outer, thick);
    canvas.drawRRect(inner, thin);
    final fill = Paint()..color = color.withValues(alpha: 0.9);
    final r = inset * 0.42;
    for (final c in [
      outer.outerRect.topLeft,
      outer.outerRect.topRight,
      outer.outerRect.bottomLeft,
      outer.outerRect.bottomRight,
    ]) {
      _star(canvas, c, r, fill, thin);
    }
    // معيّنات بنص الأضلاع.
    final mids = [
      Offset(size.width / 2, o),
      Offset(size.width / 2, size.height - o),
      Offset(o, size.height / 2),
      Offset(size.width - o, size.height / 2),
    ];
    for (final m in mids) {
      final d = Path()
        ..moveTo(m.dx, m.dy - r * 0.8)
        ..lineTo(m.dx + r * 0.8, m.dy)
        ..lineTo(m.dx, m.dy + r * 0.8)
        ..lineTo(m.dx - r * 0.8, m.dy)
        ..close();
      canvas.drawPath(d, fill);
    }
  }

  @override
  bool shouldRepaint(covariant _FramePainter old) => old.color != color || old.inset != inset;
}

/// عنوان السورة: مستطيل مزخرف بطرفين مدبّبين.
class _BannerPainter extends CustomPainter {
  final Color color;
  _BannerPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height, w = size.width;
    final tip = h * 0.55;
    Path shape(double d) => Path()
      ..moveTo(d, h / 2)
      ..lineTo(tip + d * 0.5, d)
      ..lineTo(w - tip - d * 0.5, d)
      ..lineTo(w - d, h / 2)
      ..lineTo(w - tip - d * 0.5, h - d)
      ..lineTo(tip + d * 0.5, h - d)
      ..close();
    canvas.drawPath(
        shape(1),
        Paint()
          ..shader = LinearGradient(colors: [
            color.withValues(alpha: 0.05),
            color.withValues(alpha: 0.2),
            color.withValues(alpha: 0.05),
          ]).createShader(Offset.zero & size));
    canvas.drawPath(
        shape(1),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6);
    canvas.drawPath(
        shape(h * 0.12),
        Paint()
          ..color = color.withValues(alpha: 0.6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8);
    final dot = Paint()..color = color;
    canvas.drawCircle(Offset(tip * 0.55, h / 2), h * 0.06, dot);
    canvas.drawCircle(Offset(w - tip * 0.55, h / 2), h * 0.06, dot);
  }

  @override
  bool shouldRepaint(covariant _BannerPainter old) => old.color != color;
}
