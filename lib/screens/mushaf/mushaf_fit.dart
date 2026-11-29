// حساب حجم خط صفحة المصحف (أكبر حجم تتسع به الصفحة كاملة بلا تمرير) + تجهيزه
// مسبقًا للصفحات القادمة.
//
// المشكلة التي يحلّها: كان الحساب يجري لحظة ظهور الصفحة لأول مرة (بحث ثنائي بتسع
// تخطيطات نصية كاملة على الخيط الرئيسي)، فيتقطّع التقليب عند فتح صفحة جديدة، وخاصة
// نحو الصفحات التالية (لم تُزَر قبل، فلا كاش لها). الآن:
//  1) الحساب نفسه أخفّ: تقدير تربيعي (الارتفاع ∝ مربّع الحجم) يتقارب بـ 2–3 تخطيطات.
//  2) كل تخطيط خطوة مستقلة، وتُجدوَل في أوقات الفراغ (`Priority.idle`) فلا تعمل أثناء
//     أي حركة (تقليب أو انتقال)، ولا تحجب إطارًا.
//  3) القارئ يجهّز الصفحات حول الصفحة الحالية مقدّمًا، فتصل الصفحة الجديدة والحجم جاهز.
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

  static int dbgLayouts = 0; // TEMP-DIAG
  static int dbgMicros = 0; // TEMP-DIAG
  static final Map<String, double> _cache = {};
  static final Queue<_Job> _queue = Queue();
  static bool _running = false;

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

  static void _pump() {
    if (_running || _queue.isEmpty) return;
    _running = true;
    SchedulerBinding.instance.scheduleTask<void>(() {
      _running = false;
      if (_queue.isEmpty) return;
      final job = _queue.first;
      if (!job.step()) {
        _queue.removeFirst();
        _cache[key(job.page, job.w, job.h)] = job.result!;
      }
      _pump();
    }, Priority.idle);
  }

  @visibleForTesting
  static void clear() {
    _cache.clear();
    _queue.clear();
    _running = false;
  }
}

/// حساب حجم صفحة واحدة على خطوات (كل خطوة تخطيط نصي واحد).
class _Job {
  final MushafIndex index;
  final int page;
  final double w;
  final double h;

  late final List<MushafBlock> _blocks;
  late final Map<String, String> _textOf;
  late final Iterator<void> _steps = _run().iterator;
  double? result;

  _Job(this.index, this.page, this.w, this.h) {
    final p = index.page(page);
    _blocks = p.blocks(index.surah);
    final texts = MushafRepository.instance.preparedTexts(p);
    _textOf = {for (var i = 0; i < p.ayahs.length; i++) p.ayahs[i].ref: texts[i]};
  }

  /// true لو بقي عمل.
  bool step() => _steps.moveNext();

  double _heightAt(double size) {
    // ignore: avoid_print
    if (MushafFit.dbgLayouts < 400) print('DIAG before p=$page size=$size w=$w limit=$h'); // TEMP-DIAG
    final sw = Stopwatch()..start(); // TEMP-DIAG
    final r = _heightAt0(size);
    MushafFit.dbgLayouts++; // TEMP-DIAG
    MushafFit.dbgMicros += sw.elapsedMicroseconds; // TEMP-DIAG
    // ignore: avoid_print
    if (MushafFit.dbgLayouts < 400) print('DIAG layout p=$page size=${size.toStringAsFixed(2)} h=${r.toStringAsFixed(1)} limit=${h.toStringAsFixed(1)} w=${w.toStringAsFixed(1)} us=${sw.elapsedMicroseconds}'); // TEMP-DIAG
    return r;
  }

  double _heightAt0(double size) {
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
