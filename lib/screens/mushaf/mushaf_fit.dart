// حساب حجم خط صفحة المصحف (أكبر حجم تتسع به الصفحة كاملة بلا تمرير) + تجهيزه
// مسبقًا للصفحات القادمة.
//
// المشكلة التي يحلّها: كان الحساب يجري لحظة ظهور الصفحة لأول مرة (بحث ثنائي بتسع
// تخطيطات نصية كاملة على الخيط الرئيسي)، فيتقطّع التقليب عند فتح صفحة جديدة، وخاصة
// نحو الصفحات التالية (لم تُزَر قبل، فلا كاش لها). الآن:
//  1) الحساب نفسه أخفّ: تقدير تربيعي (الارتفاع ∝ مربّع الحجم) يتقارب بـ 2–3 تخطيطات.
//  2) كل تخطيط خطوة مستقلة، تعمل بمؤقّت قصير فقط حين لا توجد حركة (لا سحب ولا حركة
//     تقليب ولا انتقال)، فلا تحجب إطارًا. (لا نستعمل `scheduleTask(Priority.idle)`:
//     حين تمنعه حركة جارية يعيد المحاولة فورًا بلا توقف، فيستهلك المعالج طوال الحركة.)
//  3) القارئ يجهّز الصفحات حول الصفحة الحالية مقدّمًا، فتصل الصفحة الجديدة والحجم جاهز.
import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../mushaf/mushaf_data.dart';
import '../../mushaf/mushaf_repository.dart';
import '../../overlay/ayah_font.dart';

const String kMushafFontFamily = 'KFGQPC Hafs';

class MushafFit {
  MushafFit._();

  static final Map<String, double> _cache = {};
  static final Queue<_Job> _queue = Queue();
  static Timer? _timer;

  /// يضبطه القارئ أثناء السحب/التقليب: لا نحسب شيئًا والإصبع على الشاشة.
  static bool scrolling = false;

  static String key(int page, double w, double h) => '$page:${w.round()}x${h.round()}';

  /// الحجم لو كان جاهزًا (وإلا null).
  static double? cached(int page, double w, double h) => _cache[key(page, w, h)];

  /// الحجم الآن (يحسبه فورًا لو ما كان جاهزًا؛ المسار البطيء الاحتياطي).
  static double sizeFor(MushafIndex index, int pageNumber, double w, double h) {
    final k = key(pageNumber, w, h);
    final hit = _cache[k];
    if (hit != null) return hit;
    final job = _Job(index, pageNumber, w, h);
    while (job.step()) {}
    return _cache[k] = job.result!;
  }

  /// يجهّز الصفحات القريبة من [center] في أوقات الفراغ: الأمامية أولًا (أحدث وأرجح).
  static void prefetchAround(MushafIndex index, int center, double w, double h,
      {int ahead = 6, int behind = 3}) {
    // نفرّغ الطابور القديم: تغيّر مركز القراءة فلا فائدة من الصفحات البعيدة.
    _queue.clear();
    final order = <int>[
      for (var d = 0; d <= ahead; d++) center + d,
      for (var d = 1; d <= behind; d++) center - d,
    ];
    for (final p in order) {
      if (p < 1 || p > index.pageCount) continue;
      if (_cache.containsKey(key(p, w, h))) continue;
      _queue.add(_Job(index, p, w, h));
    }
    _pump();
  }

  static void _pump({int delayMs = 16}) {
    if (_timer != null || _queue.isEmpty) return;
    _timer = Timer(Duration(milliseconds: delayMs), _tick);
  }

  static void _tick() {
    _timer = null;
    if (_queue.isEmpty) return;
    final sb = SchedulerBinding.instance;
    if (scrolling || sb.transientCallbackCount > 0 || sb.schedulerPhase != SchedulerPhase.idle) {
      // حركة جارية: نؤجّل قليلًا (بدون انتظار مشغول).
      _pump(delayMs: 120);
      return;
    }
    final job = _queue.first;
    if (!job.step()) {
      _queue.removeFirst();
      _cache[key(job.page, job.w, job.h)] = job.result!;
    }
    _pump();
  }

  /// يوقف التجهيز (عند إغلاق القارئ).
  static void cancel() {
    _timer?.cancel();
    _timer = null;
    _queue.clear();
  }

  @visibleForTesting
  static void clear() {
    cancel();
    _cache.clear();
    scrolling = false;
  }
}

/// تكبير خط "مصحفي" بالأزرار (طلب أنس 2026-12-01).
///
/// القارئ يختار **حجم خط** (لا نسبة)، فيبقى الحجم نفسه وهو يقلّب الصفحات (الصفحة
/// الكثيفة والقصيرة بالحجم نفسه). 0 = "الصفحة كاملة". الحجم الفعلي لأي صفحة هو
/// الأكبر من حجمها الكامل والحجم المختار: لو كانت الصفحة تتسع كاملة بخط أكبر من
/// المختار نعرضها كاملة. ولما يزيد الحجم عن الصفحة الكاملة، النص يلتف من جديد
/// بالعرض نفسه وتطول الصفحة، فتنسحب للأعلى والأسفل.
class MushafZoom {
  MushafZoom._();

  /// درجات الحجم (بكسل منطقي). تبدأ صغيرة لتناسب الشاشة بالعرض (الصفحة الكاملة
  /// بالعرض خطها 6–9 فقط)، وتنتهي بحجم كبير جدًا لضعاف البصر.
  static const List<double> levels = [14, 16, 18, 20, 22, 25, 28, 32, 36, 40, 44];

  /// الفرق الأدنى بين درجتين ليُحسّ الفرق (6%).
  static const double _step = 1.06;

  static double effective(double fit, double chosen) => chosen > fit ? chosen : fit;

  static bool isZoomed(double fit, double chosen) => chosen > fit * 1.001;

  /// الدرجة التالية للتكبير، أو null عند الحد الأعلى.
  static double? zoomIn(double fit, double chosen) {
    final cur = effective(fit, chosen);
    for (final l in levels) {
      if (l > cur * _step) return l;
    }
    return null;
  }

  /// الدرجة التالية للتصغير (0 = الصفحة كاملة)، أو null لو كانت الصفحة كاملة أصلًا.
  static double? zoomOut(double fit, double chosen) {
    if (!isZoomed(fit, chosen)) return null;
    for (final l in levels.reversed) {
      if (l < chosen / _step) return l > fit * _step ? l : 0;
    }
    return 0;
  }

  /// النسبة إلى الصفحة الكاملة (100 = كاملة).
  static int percent(double fit, double chosen) => (effective(fit, chosen) / fit * 100).round();
}

/// حساب حجم صفحة واحدة على خطوات (كل خطوة تخطيط نصي واحد).
class _Job {
  final MushafIndex index;
  final int page;
  final double w;
  final double h;

  // كسول: لا شيء يُحسب عند الإنشاء (الإنشاء يحدث أثناء التقليب)، بل في أول خطوة.
  late final List<MushafBlock> _blocks = index.page(page).blocks(index.surah);
  late final Map<String, String> _textOf = () {
    final p = index.page(page);
    final texts = MushafRepository.instance.preparedTexts(p);
    return {for (var i = 0; i < p.ayahs.length; i++) p.ayahs[i].ref: texts[i]};
  }();
  late final Iterator<void> _steps = _run().iterator;
  double? result;

  _Job(this.index, this.page, this.w, this.h);

  /// true لو بقي عمل.
  bool step() => _steps.moveNext();

  double _heightAt(double size) {
    var total = 0.0;
    for (final b in _blocks) {
      switch (b) {
        case final SurahHeaderBlock hb:
          total += size * 2.7;
          if (hb.showBasmala) total += size * 1.95 + size * 0.2;
        case final AyahRunBlock rb:
          final tp = TextPainter(
            text: TextSpan(children: [
              for (final a in rb.ayahs)
                TextSpan(
                  text: '${_textOf[a.ref]} ${AyahFont.kfgqpcHafs.ayahNumberMark(a.ayah)} ',
                  style: TextStyle(fontFamily: kMushafFontFamily, fontSize: size, height: 1.95),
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

  Iterable<void> _run() sync* {
    // سقف الحجم: ما نكبّر الصفحات القصيرة (الفاتحة وأول البقرة) أكثر من اللازم.
    final maxSize = w * 0.068;
    const minSize = 8.0;
    var hh = _heightAt(maxSize);
    if (hh <= h) {
      result = maxSize;
      return;
    }
    yield null;
    // ارتفاع النص تقريبًا ∝ مربّع الحجم، فالتقدير يقترب بسرعة (بهامش 0.5% للأمان).
    double s = (maxSize * math.sqrt(h / hh) * 0.995).clamp(minSize, maxSize).toDouble();
    for (var i = 0; i < 4; i++) {
      hh = _heightAt(s);
      yield null;
      if (hh <= h && hh >= h * 0.975) break;
      s = (s * math.sqrt(h / hh) * 0.995).clamp(minSize, maxSize).toDouble();
    }
    // ضمان: الصفحة كلها تتسع (وإلا نصغّر قليلًا حتى تتسع).
    var guard = 0;
    while (s > minSize && guard++ < 6) {
      hh = _heightAt(s);
      yield null;
      if (hh <= h) break;
      s = math.max(minSize, s * 0.97);
    }
    result = s;
  }
}
