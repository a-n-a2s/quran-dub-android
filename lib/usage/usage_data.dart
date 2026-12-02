// بيانات الاستخدام (طلب أنس 2026-12-02): ثواني كل خاصية بكل يوم، والصفحات المقروءة،
// وعدّادات (مثل التسبيح). جزء صافٍ بلا Flutter: يُختبر مباشرة، ويُحفظ محليًا فقط.
import 'dart:convert';
import 'dart:io';

/// معرّفات الخصائص المتتبَّعة.
const List<String> kUsageFeatures = [
  'mushaf',
  'adhkar',
  'duas',
  'khatma',
  'names',
  'guide',
  'tasbih',
  'editor',
];

/// مفتاح اليوم `yyyy-MM-dd`.
String usageDayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

class UsageDay {
  final Map<String, int> secs;
  final Set<int> pages;
  final Map<String, int> counts;
  UsageDay({Map<String, int>? secs, Set<int>? pages, Map<String, int>? counts})
      : secs = secs ?? {},
        pages = pages ?? {},
        counts = counts ?? {};

  int get totalSecs => secs.values.fold(0, (a, b) => a + b);
  bool get active => totalSecs > 0 || pages.isNotEmpty || counts.values.any((v) => v > 0);

  Map<String, Object?> toJson() => {
        if (secs.isNotEmpty) 's': secs,
        if (pages.isNotEmpty) 'p': (pages.toList()..sort()),
        if (counts.isNotEmpty) 'c': counts,
      };

  static UsageDay fromJson(Object? j) {
    final d = UsageDay();
    if (j is! Map) return d;
    final s = j['s'];
    if (s is Map) {
      s.forEach((k, v) {
        if (k is String && v is int && v > 0) d.secs[k] = v;
      });
    }
    final p = j['p'];
    if (p is List) {
      for (final v in p) {
        if (v is int && v >= 1 && v <= 604) d.pages.add(v);
      }
    }
    final c = j['c'];
    if (c is Map) {
      c.forEach((k, v) {
        if (k is String && v is int && v > 0) d.counts[k] = v;
      });
    }
    return d;
  }
}

class UsageData {
  final Map<String, UsageDay> days;
  UsageData([Map<String, UsageDay>? days]) : days = days ?? {};

  UsageDay _at(DateTime d) => days.putIfAbsent(usageDayKey(d), UsageDay.new);

  void addSeconds(String feature, int secs, DateTime day) {
    if (secs <= 0) return;
    final d = _at(day);
    d.secs[feature] = (d.secs[feature] ?? 0) + secs;
  }

  /// يسجّل قراءة الصفحة [page]؛ يرجع true إن كانت جديدة بهذا اليوم.
  bool addPage(int page, DateTime day) {
    if (page < 1 || page > 604) return false;
    return _at(day).pages.add(page);
  }

  void addCount(String key, int n, DateTime day) {
    if (n <= 0) return;
    final d = _at(day);
    d.counts[key] = (d.counts[key] ?? 0) + n;
  }

  UsageDay? on(DateTime d) => days[usageDayKey(d)];

  Iterable<UsageDay> _range(DateTime from, DateTime to) sync* {
    var d = _day(from);
    final end = _day(to);
    while (!d.isAfter(end)) {
      final u = days[usageDayKey(d)];
      if (u != null) yield u;
      d = DateTime(d.year, d.month, d.day + 1);
    }
  }

  int seconds(DateTime from, DateTime to, [String? feature]) {
    var n = 0;
    for (final u in _range(from, to)) {
      n += feature == null ? u.totalSecs : (u.secs[feature] ?? 0);
    }
    return n;
  }

  Map<String, int> featureTotals(DateTime from, DateTime to) {
    final m = <String, int>{};
    for (final u in _range(from, to)) {
      u.secs.forEach((k, v) => m[k] = (m[k] ?? 0) + v);
    }
    return m;
  }

  int pages(DateTime from, DateTime to) => _range(from, to).fold(0, (n, u) => n + u.pages.length);

  int count(String key, DateTime from, DateTime to) =>
      _range(from, to).fold(0, (n, u) => n + (u.counts[key] ?? 0));

  int activeDays(DateTime from, DateTime to) => _range(from, to).where((u) => u.active).length;

  int get allSeconds => days.values.fold(0, (n, u) => n + u.totalSecs);
  int get allPages => days.values.fold(0, (n, u) => n + u.pages.length);
  int allCount(String key) => days.values.fold(0, (n, u) => n + (u.counts[key] ?? 0));

  /// أيام متتالية نشطة تنتهي اليوم (أو أمس إن لم يبدأ نشاط اليوم بعد).
  int streak(DateTime today) {
    var d = _day(today);
    if (!(on(d)?.active ?? false)) d = DateTime(d.year, d.month, d.day - 1);
    var n = 0;
    while (on(d)?.active ?? false) {
      n++;
      d = DateTime(d.year, d.month, d.day - 1);
    }
    return n;
  }

  /// أطول سلسلة أيام متتالية بكل التاريخ.
  int get bestStreak {
    final keys = [for (final e in days.entries) if (e.value.active) e.key]..sort();
    var best = 0, run = 0;
    DateTime? prev;
    for (final k in keys) {
      final p = k.split('-').map(int.parse).toList();
      final d = DateTime(p[0], p[1], p[2]);
      run = prev != null && DateTime(prev.year, prev.month, prev.day + 1) == d ? run + 1 : 1;
      if (run > best) best = run;
      prev = d;
    }
    return best;
  }

  Map<String, Object?> toJson() => {
        'v': 1,
        'days': {for (final e in days.entries) if (e.value.active) e.key: e.value.toJson()},
      };

  static UsageData fromJson(Object? j) {
    final out = UsageData();
    if (j is! Map || j['days'] is! Map) return out;
    (j['days'] as Map).forEach((k, v) {
      if (k is String && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(k)) out.days[k] = UsageDay.fromJson(v);
    });
    return out;
  }
}

class UsageStore {
  final File file;
  UsageStore(this.file);

  Future<UsageData> load() async {
    try {
      if (!await file.exists()) return UsageData();
      return UsageData.fromJson(jsonDecode(await file.readAsString()));
    } catch (_) {
      return UsageData();
    }
  }

  Future<void> save(UsageData d) async {
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(d.toJson()), flush: true);
    await tmp.rename(file.path);
  }
}
