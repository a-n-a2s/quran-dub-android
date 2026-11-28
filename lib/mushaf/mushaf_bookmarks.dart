// علامات "مصحفي" (يوم 11): مكان القراءة المحفوظ (كبسة "احفظ مكاني")، وآخر صفحة
// انفتحت (تلقائي)، والآيات المعلّمة. ملف JSON محلي بكتابة آمنة (ملف مؤقت ثم
// rename) زي باقي المخازن؛ ملف تالف = فاضي بدون انهيار. جزء صافي.
import 'dart:convert';
import 'dart:io';

import 'mushaf_data.dart';

class AyahMark {
  final int surah;
  final int ayah;
  final int page;
  final DateTime at;
  const AyahMark(this.surah, this.ayah, this.page, this.at);

  Map<String, Object?> toJson() => {'s': surah, 'a': ayah, 'p': page, 'at': at.toIso8601String()};

  static AyahMark? fromJson(Object? j) {
    if (j is! Map || j['s'] is! int || j['a'] is! int || j['p'] is! int) return null;
    return AyahMark(j['s'] as int, j['a'] as int, j['p'] as int,
        DateTime.tryParse('${j['at']}') ?? DateTime.fromMillisecondsSinceEpoch(0));
  }
}

class MushafBookmarks {
  /// الصفحة اللي حفظها المستخدم بكبسة "احفظ مكاني".
  final int? savedPage;
  final DateTime? savedAt;

  /// آخر صفحة انفتحت (بتنحفظ لحالها).
  final int? lastPage;

  /// الآيات المعلّمة (من لوحة الآية)، الأحدث أول.
  final List<AyahMark> marks;

  const MushafBookmarks({this.savedPage, this.savedAt, this.lastPage, this.marks = const []});

  static const empty = MushafBookmarks();

  /// الصفحة اللي بيكمّل منها ("تابع القراءة"): المحفوظة، وإلا آخر وحدة.
  int? get continuePage => savedPage ?? lastPage;

  static int? _page(Object? v) => v is int && v >= 1 && v <= kMushafPages ? v : null;

  MushafBookmarks savePage(int page, {DateTime? now}) => MushafBookmarks(
        savedPage: _page(page),
        savedAt: now ?? DateTime.now(),
        lastPage: _page(page) ?? lastPage,
        marks: marks,
      );

  MushafBookmarks clearSaved() => MushafBookmarks(lastPage: lastPage, marks: marks);

  MushafBookmarks visit(int page) =>
      MushafBookmarks(savedPage: savedPage, savedAt: savedAt, lastPage: _page(page) ?? lastPage, marks: marks);

  bool isMarked(int surah, int ayah) => marks.any((m) => m.surah == surah && m.ayah == ayah);

  /// بتعلّم الآية لو مش معلّمة، وبتشيل العلامة لو معلّمة.
  MushafBookmarks toggleMark(int surah, int ayah, int page, {DateTime? now}) {
    final has = isMarked(surah, ayah);
    final next = has
        ? marks.where((m) => !(m.surah == surah && m.ayah == ayah)).toList()
        : [AyahMark(surah, ayah, page, now ?? DateTime.now()), ...marks];
    return MushafBookmarks(savedPage: savedPage, savedAt: savedAt, lastPage: lastPage, marks: next);
  }

  Map<String, Object?> toJson() => {
        'v': 1,
        if (savedPage != null) 'saved_page': savedPage,
        if (savedAt != null) 'saved_at': savedAt!.toIso8601String(),
        if (lastPage != null) 'last_page': lastPage,
        'marks': [for (final m in marks) m.toJson()],
      };

  static MushafBookmarks fromJson(Object? j) {
    if (j is! Map) return empty;
    return MushafBookmarks(
      savedPage: _page(j['saved_page']),
      savedAt: j['saved_at'] is String ? DateTime.tryParse(j['saved_at'] as String) : null,
      lastPage: _page(j['last_page']),
      marks: [
        if (j['marks'] is List)
          for (final m in j['marks'] as List)
            if (AyahMark.fromJson(m) case final mk?) mk,
      ],
    );
  }
}

class MushafBookmarkStore {
  final File file;
  MushafBookmarkStore(this.file);

  Future<MushafBookmarks> load() async {
    try {
      if (!await file.exists()) return MushafBookmarks.empty;
      return MushafBookmarks.fromJson(jsonDecode(await file.readAsString()));
    } catch (_) {
      return MushafBookmarks.empty;
    }
  }

  Future<void> save(MushafBookmarks b) async {
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(b.toJson()), flush: true);
    await tmp.rename(file.path);
  }
}
