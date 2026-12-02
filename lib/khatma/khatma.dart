// الختمة (طلب أنس 2026-12-02): اسم، فترة (من تاريخ إلى تاريخ)، خطة ورد يومي،
// الأيام المنجزة، وتنبيه يومي اختياري. ملف JSON محلي بكتابة آمنة. جزء صافٍ ما عدا
// مخزن الملفات.
import 'dart:convert';
import 'dart:io';

import '../mushaf/mushaf_data.dart' show kMushafPages;
import 'khatma_plan.dart';

/// تاريخ بلا وقت (توقيت الجهاز).
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

/// عدد الأيام من [a] إلى [b] (ب تاريخ بلا وقت، آمن مع تغيّر التوقيت الصيفي).
int daysBetween(DateTime a, DateTime b) =>
    DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

class Khatma {
  /// معرّف ثابت (طابع إنشاء بالميلي ثانية).
  final String id;
  final String name;

  /// يوم البدء (بلا وقت).
  final DateTime start;
  final KhatmaPlan plan;
  final KhatmaSplit split;

  /// الأيام المنجزة (١-مبدوءة).
  final Set<int> doneDays;

  /// وقت التنبيه اليومي بالدقائق بعد منتصف الليل، أو null إن لم يُفعَّل.
  final int? reminderMinutes;
  final DateTime createdAt;
  final DateTime? finishedAt;

  const Khatma({
    required this.id,
    required this.name,
    required this.start,
    required this.plan,
    this.split = KhatmaSplit.pages,
    this.doneDays = const {},
    this.reminderMinutes,
    required this.createdAt,
    this.finishedAt,
  });

  int get days => plan.days;

  /// آخر يوم بالختمة.
  DateTime get end => addDays(start, days - 1);

  bool get finished => finishedAt != null;

  /// معرّف الإشعار بالنظام (ثابت لهذه الختمة).
  int get notificationId => createdAt.millisecondsSinceEpoch % 1000000000;

  int get pagesRead => doneDays.fold<int>(0, (n, d) => n + (d >= 1 && d <= days ? plan.pagesOf(d) : 0));

  double get progress => pagesRead / kMushafPages;

  /// رقم اليوم بالختمة للتاريخ [date] (١ = يوم البدء؛ قد يكون صفرًا أو سالبًا قبله، أو أكبر من [days] بعده).
  int dayOn(DateTime date) => daysBetween(start, dateOnly(date)) + 1;

  /// يوم اليوم محصورًا بين ١ و[days].
  int currentDay(DateTime now) => dayOn(now).clamp(1, days);

  bool hasStarted(DateTime now) => dayOn(now) >= 1;

  /// الأيام الفائتة: أيام انقضت قبل اليوم ولم تُنجَز.
  int missedDays(DateTime now) {
    final today = dayOn(now);
    var n = 0;
    for (var d = 1; d <= days && d < today; d++) {
      if (!doneDays.contains(d)) n++;
    }
    return n;
  }

  /// أول يوم لم يُنجز (الورد الذي يُقرأ الآن)، أو null إن اكتملت كل الأيام.
  int? get nextUndoneDay {
    for (var d = 1; d <= days; d++) {
      if (!doneDays.contains(d)) return d;
    }
    return null;
  }

  /// يقلب إنجاز اليوم [day]. إن اكتملت كل الأيام تُسجَّل [finishedAt].
  Khatma toggleDay(int day, {DateTime? now}) {
    if (day < 1 || day > days) return this;
    final next = {...doneDays};
    next.contains(day) ? next.remove(day) : next.add(day);
    final all = next.length == days;
    return copyWith(
      doneDays: next,
      finishedAt: all ? (finishedAt ?? now ?? DateTime.now()) : null,
      clearFinished: !all,
    );
  }

  Khatma copyWith({
    String? name,
    KhatmaPlan? plan,
    KhatmaSplit? split,
    Set<int>? doneDays,
    int? reminderMinutes,
    bool clearReminder = false,
    DateTime? finishedAt,
    bool clearFinished = false,
  }) =>
      Khatma(
        id: id,
        name: name ?? this.name,
        start: start,
        plan: plan ?? this.plan,
        split: split ?? this.split,
        doneDays: doneDays ?? this.doneDays,
        reminderMinutes: clearReminder ? null : (reminderMinutes ?? this.reminderMinutes),
        createdAt: createdAt,
        finishedAt: clearFinished ? null : (finishedAt ?? this.finishedAt),
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'start': _fmtDate(start),
        'ends': plan.ends,
        'split': split.name,
        'done': (doneDays.toList()..sort()),
        if (reminderMinutes != null) 'remind': reminderMinutes,
        'created': createdAt.toIso8601String(),
        if (finishedAt != null) 'finished': finishedAt!.toIso8601String(),
      };

  static Khatma? fromJson(Object? j) {
    if (j is! Map) return null;
    final plan = KhatmaPlan.tryFromEnds(j['ends']);
    final start = DateTime.tryParse('${j['start']}');
    final created = DateTime.tryParse('${j['created']}');
    if (plan == null || start == null || created == null || j['id'] is! String) return null;
    final remind = j['remind'];
    return Khatma(
      id: j['id'] as String,
      name: j['name'] is String ? (j['name'] as String) : '',
      start: dateOnly(start),
      plan: plan,
      split: KhatmaSplit.parse(j['split']),
      doneDays: {
        if (j['done'] is List)
          for (final d in j['done'] as List)
            if (d is int && d >= 1 && d <= plan.days) d,
      },
      reminderMinutes: remind is int && remind >= 0 && remind < 1440 ? remind : null,
      createdAt: created,
      finishedAt: j['finished'] is String ? DateTime.tryParse(j['finished'] as String) : null,
    );
  }

  static String _fmtDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

/// كل الختمات (الجارية والمكتملة).
class KhatmaList {
  final List<Khatma> items;
  const KhatmaList([this.items = const []]);

  static const empty = KhatmaList();

  /// الجارية: الأحدث إنشاءً أولًا.
  List<Khatma> get active =>
      (items.where((k) => !k.finished).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt)));

  /// المكتملة: الأحدث إتمامًا أولًا.
  List<Khatma> get completed => (items.where((k) => k.finished).toList()
    ..sort((a, b) => b.finishedAt!.compareTo(a.finishedAt!)));

  Khatma? byId(String id) {
    for (final k in items) {
      if (k.id == id) return k;
    }
    return null;
  }

  KhatmaList upsert(Khatma k) {
    final i = items.indexWhere((x) => x.id == k.id);
    final next = [...items];
    if (i < 0) {
      next.add(k);
    } else {
      next[i] = k;
    }
    return KhatmaList(next);
  }

  KhatmaList remove(String id) => KhatmaList([for (final k in items) if (k.id != id) k]);

  Map<String, Object?> toJson() => {'v': 1, 'items': [for (final k in items) k.toJson()]};

  static KhatmaList fromJson(Object? j) {
    if (j is! Map || j['items'] is! List) return empty;
    return KhatmaList([
      for (final e in j['items'] as List)
        if (Khatma.fromJson(e) case final k?) k,
    ]);
  }
}

class KhatmaStore {
  final File file;
  KhatmaStore(this.file);

  Future<KhatmaList> load() async {
    try {
      if (!await file.exists()) return KhatmaList.empty;
      return KhatmaList.fromJson(jsonDecode(await file.readAsString()));
    } catch (_) {
      return KhatmaList.empty;
    }
  }

  Future<void> save(KhatmaList l) async {
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(l.toJson()), flush: true);
    await tmp.rename(file.path);
  }
}
