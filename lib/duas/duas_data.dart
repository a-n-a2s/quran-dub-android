// بيانات الأدعية (طلب أنس 2026-12-02): ١٨ خانة من «حصن المسلم» (القحطاني) بأربع
// لغات مع مصدر الحديث، وأدعية قرآنية داخل الخانات المناسبة.
//
// الملف `assets/duas/duas.json` يُولَّد بالسكربت `tool/duas/build_duas.py` من مصادره
// حرفيًا (انظر ترويسته): لا يُكتب أي نص ديني أو ترجمة بيد المطوّر. نصوص الأدعية
// القرآنية وترجماتها من أصول القرآن وملفات QuranEnc الموجودة بالتطبيق.
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// دعاء واحد.
class DuaItem {
  /// معرّف ثابت: رقم الدعاء بحصن المسلم، أو `q<سورة>-<آية>` للقرآني.
  final String id;

  /// عدد التكرار الوارد بالمصدر (١ لمرة واحدة).
  final int repeat;
  final Map<String, String> _text;
  final Map<String, String> _ref;

  /// دعاء قرآني (آية كاملة).
  final bool quran;
  final int? surah;
  final int? ayah;
  final int? toAyah;

  const DuaItem({
    required this.id,
    required this.repeat,
    required Map<String, String> text,
    Map<String, String> ref = const {},
    this.quran = false,
    this.surah,
    this.ayah,
    this.toAyah,
  })  : _text = text,
        _ref = ref;

  String get ar => _text['ar'] ?? '';

  /// ترجمة اللغة [lang] (en / ms / id)، أو null إن لم توجد.
  String? translation(String lang) {
    if (lang == 'ar') return null;
    final t = _text[lang];
    return t == null || t.trim().isEmpty ? null : t.trim();
  }

  /// مصدر الحديث بلغة [lang]. بالعربية يُعرض المصدر الإنجليزي (المصدر لا يوفّر
  /// تخريجًا عربيًا). null للأدعية القرآنية (مرجعها السورة والآية).
  String? reference(String lang) {
    final r = _ref[lang == 'ar' ? 'en' : lang] ?? _ref['en'];
    return r == null || r.trim().isEmpty ? null : r.trim();
  }
}

/// مجموعة أدعية بعنوان واحد (فصل من «حصن المسلم»).
class DuaGroup {
  final int id;
  final Map<String, String> _title;
  final List<DuaItem> items;
  const DuaGroup({required this.id, required Map<String, String> title, required this.items})
      : _title = title;

  String title(String lang) => _title[lang] ?? _title['en'] ?? _title['ar'] ?? '';
}

/// خانة (تصنيف) من خانات الأدعية.
class DuaCategory {
  /// معرّف يطابق مفتاح الاسم `duas.cat.<id>` بجدول النصوص.
  final String id;

  /// اسم الأيقونة (يُحوَّل لأيقونة بالواجهة).
  final String icon;
  final List<DuaGroup> groups;

  /// أدعية قرآنية مناسبة لهذه الخانة.
  final List<DuaItem> quranItems;
  const DuaCategory({
    required this.id,
    required this.icon,
    required this.groups,
    required this.quranItems,
  });

  int get count => groups.fold<int>(0, (n, g) => n + g.items.length) + quranItems.length;
}

class DuasData {
  final List<DuaCategory> categories;
  const DuasData(this.categories);

  int get total => categories.fold<int>(0, (n, c) => n + c.count);

  static DuasData parse(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final groups = <int, DuaGroup>{};
    (j['groups'] as Map<String, dynamic>).forEach((k, v) {
      final g = v as Map<String, dynamic>;
      groups[int.parse(k)] = DuaGroup(
        id: int.parse(k),
        title: _strMap(g['t']),
        items: [
          for (final e in g['items'] as List)
            DuaItem(
              id: '${(e as Map)['i']}',
              repeat: ((e['r'] as num?) ?? 1).toInt().clamp(1, 1000),
              text: {
                for (final l in const ['ar', 'en', 'ms', 'id'])
                  if (e[l] is String) l: e[l] as String,
              },
              ref: _strMap(e['ref']),
            ),
        ],
      );
    });
    final quranByCat = <String, List<DuaItem>>{};
    for (final e in (j['quran'] as List? ?? const [])) {
      final m = e as Map<String, dynamic>;
      quranByCat.putIfAbsent(m['cat'] as String, () => []).add(DuaItem(
            id: m['i'] as String,
            repeat: 1,
            text: {
              for (final l in const ['ar', 'en', 'ms', 'id'])
                if (m[l] is String) l: m[l] as String,
            },
            quran: true,
            surah: (m['s'] as num).toInt(),
            ayah: (m['a'] as num).toInt(),
            toAyah: (m['to'] as num).toInt(),
          ));
    }
    return DuasData([
      for (final c in j['categories'] as List)
        DuaCategory(
          id: (c as Map)['id'] as String,
          icon: c['icon'] as String,
          groups: [for (final g in c['groups'] as List) groups[(g as num).toInt()]!],
          quranItems: quranByCat[c['id']] ?? const [],
        ),
    ]);
  }

  static Map<String, String> _strMap(Object? o) => {
        if (o is Map)
          for (final e in o.entries)
            if (e.value is String) '${e.key}': e.value as String,
      };
}

class DuasRepository {
  DuasRepository._();
  static final DuasRepository instance = DuasRepository._();

  static const String asset = 'assets/duas/duas.json';

  Future<DuasData>? _cache;

  @visibleForTesting
  void putForTest(DuasData d) => _cache = Future.value(d);

  Future<DuasData> load() => _cache ??= () async {
        final raw = await rootBundle.loadString(asset);
        return DuasData.parse(raw);
      }();
}
