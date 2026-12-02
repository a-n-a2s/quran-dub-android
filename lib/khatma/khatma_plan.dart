// خطة الختمة: كيف تُقسَّم صفحات المصحف (٦٠٤) على أيام الختمة (طلب أنس 2026-12-02).
// جزء صافٍ بلا Flutter: يعمل بالاختبارات.
//
// الخطة قائمة نهايات: `ends[i]` = آخر صفحة باليوم i+1، تصاعدية بدقة وتنتهي عند ٦٠٤.
// أوضاع التقسيم: متساوٍ بالصفحات، أو عند حدود السور، أو عند حدود الأجزاء، أو حر
// (يبدأ متساويًا ثم يعدّل المستخدم نهاية أي يوم بنفسه).
import '../mushaf/mushaf_data.dart' show kMushafPages;

enum KhatmaSplit {
  pages,
  surahs,
  juz,
  free;

  static KhatmaSplit parse(Object? v) =>
      KhatmaSplit.values.firstWhere((s) => s.name == v, orElse: () => KhatmaSplit.pages);
}

class KhatmaPlan {
  /// `ends[i]` = آخر صفحة باليوم i+1.
  final List<int> ends;
  const KhatmaPlan._(this.ends);

  /// أكبر عدد أيام ممكن (يوم لكل صفحة).
  static const int maxDays = kMushafPages;

  /// خطة من قائمة نهايات. ترمي [ArgumentError] إن لم تكن صالحة.
  factory KhatmaPlan.fromEnds(List<int> ends) {
    final p = tryFromEnds(ends);
    if (p == null) throw ArgumentError('نهايات خطة غير صالحة');
    return p;
  }

  static KhatmaPlan? tryFromEnds(Object? raw) {
    if (raw is! List || raw.isEmpty || raw.length > maxDays) return null;
    final out = <int>[];
    var prev = 0;
    for (final e in raw) {
      if (e is! int || e <= prev || e > kMushafPages) return null;
      out.add(e);
      prev = e;
    }
    if (out.last != kMushafPages) return null;
    return KhatmaPlan._(List.unmodifiable(out));
  }

  int get days => ends.length;

  /// أول صفحة باليوم [day] (١-مبدوء).
  int startOf(int day) => day <= 1 ? 1 : ends[day - 2] + 1;

  /// آخر صفحة باليوم [day].
  int endOf(int day) => ends[day - 1];

  int pagesOf(int day) => endOf(day) - startOf(day) + 1;

  /// تقسيم متساوٍ بالصفحات على [days] يومًا.
  factory KhatmaPlan.even(int days) {
    final n = days.clamp(1, maxDays);
    return KhatmaPlan._(List.unmodifiable([
      for (var i = 1; i <= n; i++) i == n ? kMushafPages : (i * kMushafPages / n).round(),
    ]));
  }

  /// تقسيم قريب من المتساوي لكن تنتهي أيامه عند أقرب حد من [boundaries]
  /// (صفحات يمكن أن ينتهي عندها يوم، مثل صفحة قبل بداية سورة أو جزء). إن لم يوجد حد
  /// قريب (ضمن نصف متوسط الورد) تُستعمل نقطة التقسيم المتساوي.
  factory KhatmaPlan.snapped(int days, List<int> boundaries) {
    final n = days.clamp(1, maxDays);
    final cands = (boundaries.where((b) => b >= 1 && b < kMushafPages).toSet().toList())..sort();
    final avg = kMushafPages / n;
    final tolerance = avg * 0.5 < 2 ? 2 : avg * 0.5;
    final ends = <int>[];
    var prev = 0;
    for (var i = 1; i < n; i++) {
      final target = (i * kMushafPages / n).round();
      final maxEnd = kMushafPages - (n - i); // صفحة على الأقل لكل يوم باقٍ
      int? best;
      for (final c in cands) {
        if (c <= prev || c > maxEnd) continue;
        if (best == null || (c - target).abs() < (best - target).abs()) best = c;
      }
      var e = best != null && (best - target).abs() <= tolerance ? best : target;
      if (e <= prev) e = prev + 1;
      if (e > maxEnd) e = maxEnd;
      ends.add(e);
      prev = e;
    }
    ends.add(kMushafPages);
    return KhatmaPlan._(List.unmodifiable(ends));
  }

  /// أصغر وأكبر نهاية يمكن اختيارها لليوم [day] (تُبقي صفحة على الأقل لكل يوم لاحق).
  ({int min, int max}) endRange(int day) =>
      (min: startOf(day), max: kMushafPages - (days - day));

  /// يجعل نهاية اليوم [day] هي [end]، ويعيد توزيع الصفحات المتبقية بالتساوي على
  /// الأيام التالية. آخر يوم لا تتغير نهايته (٦٠٤). يرجع هذه الخطة إن كان [end] غير ممكن.
  KhatmaPlan withEnd(int day, int end) {
    if (day < 1 || day >= days) return this;
    final r = endRange(day);
    if (end < r.min || end > r.max) return this;
    final remaining = days - day;
    final left = kMushafPages - end;
    final next = <int>[
      ...ends.sublist(0, day - 1),
      end,
      for (var j = 1; j <= remaining; j++)
        j == remaining ? kMushafPages : end + (j * left / remaining).round(),
    ];
    return KhatmaPlan._(List.unmodifiable(next));
  }
}
