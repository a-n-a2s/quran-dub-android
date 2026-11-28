// صفحة مصحف وحدة (يوم 11): إطار مزخرف ذهبي، رأس (اسم السورة والجزء)، رقم الصفحة
// تحت، وعنوان السورة والبسملة ببداية كل سورة. الآيات ورا بعض بنص مضبوط على
// الطرفين بخط مصحف المدينة (KFGQPC)، ورقم الآية بعلامة نهاية الآية زي المصحف.
// الكبسة على آية: بتتلوّن بحركة ناعمة وبتبلّغ الشاشة (لوحة الخيارات).
//
// حجم الخط بيتحسب **مرة وحدة لكل صفحة وحجم** (بحث ثنائي بـ TextPainter) عشان
// الصفحة كلها تتسع بدون تمرير، وبيتخزّن بكاش، فالتقليب ما بيعيد الحساب.
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../mushaf/mushaf_data.dart';
import '../../mushaf/mushaf_repository.dart';
import '../../overlay/ayah_font.dart';
import '../../ui/app_theme.dart';

const String kMushafFont = 'KFGQPC Hafs';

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

  const MushafPageView({
    super.key,
    required this.index,
    required this.pageNumber,
    this.selected,
    this.onAyahTap,
  });

  @override
  State<MushafPageView> createState() => _MushafPageViewState();
}

class _MushafPageViewState extends State<MushafPageView> with SingleTickerProviderStateMixin {
  final Map<String, TapGestureRecognizer> _taps = {};
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 380));

  static final Map<String, double> _fitCache = {};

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
  }

  @override
  void dispose() {
    for (final t in _taps.values) {
      t.dispose();
    }
    _pulse.dispose();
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
      final w = box.maxWidth, h = box.maxHeight;
      // هوامش الإطار.
      final frame = math.max(10.0, w * 0.035);
      final innerW = w - frame * 2 - w * 0.05;
      final head = math.max(26.0, h * 0.045);
      final innerH = h - frame * 2 - head * 2 - h * 0.02;
      return Container(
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
                Expanded(
                  child: AnimatedBuilder(
                    animation: _pulse,
                    builder: (_, __) => _content(context, page, c, innerW, innerH),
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
    });
  }

  Widget _content(BuildContext context, MushafPage page, MushafColors c, double w, double h) {
    final blocks = page.blocks(widget.index.surah);
    final texts = MushafRepository.instance.preparedTexts(page);
    final textOf = <String, String>{
      for (var i = 0; i < page.ayahs.length; i++) page.ayahs[i].ref: texts[i],
    };
    final key = '${page.number}:${w.round()}x${h.round()}';
    final size = _fitCache[key] ??= _fitFontSize(blocks, textOf, w, h);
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
    // الحجم محسوب ليتسع، بس لو خط النظام مكبّر أو القياس غلط بشي بكسل، الصفحة
    // بتنمرّر عمودياً بدل ما تنقص (ما بتتعارض مع تقليب الصفحات الأفقي).
    return SingleChildScrollView(
      physics: const ClampingScrollPhysics(),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: h),
        child: Center(
          child: MediaQuery.withNoTextScaling(
            child: Column(
                mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
          ),
        ),
      ),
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

  /// أكبر حجم خط بيخلّي الصفحة كلها تتسع (بحث ثنائي).
  static double _fitFontSize(List<MushafBlock> blocks, Map<String, String> textOf, double w, double h) {
    double heightAt(double size) {
      var total = 0.0;
      for (final b in blocks) {
        switch (b) {
          case final SurahHeaderBlock hb:
            total += size * 2.7;
            if (hb.showBasmala) total += size * 1.95 + size * 0.2;
          case final AyahRunBlock rb:
            final tp = TextPainter(
              text: TextSpan(children: [
                for (final a in rb.ayahs)
                  TextSpan(
                    text: '${textOf[a.ref]} ${AyahFont.kfgqpcHafs.ayahNumberMark(a.ayah)} ',
                    style: TextStyle(fontFamily: kMushafFont, fontSize: size, height: 1.95),
                  ),
              ]),
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.justify,
            )..layout(maxWidth: w);
            total += tp.height;
            tp.dispose();
        }
      }
      return total;
    }

    // سقف الحجم: ما بنكبّر الصفحات القصيرة (الفاتحة وأول البقرة) أكثر من اللازم.
    final maxSize = w * 0.068;
    var lo = 8.0, hi = maxSize;
    if (heightAt(hi) <= h) return hi;
    for (var i = 0; i < 9; i++) {
      final mid = (lo + hi) / 2;
      if (heightAt(mid) <= h) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    return lo;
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
