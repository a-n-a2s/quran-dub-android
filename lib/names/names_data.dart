// أسماء الله الحسنى (طلب أنس 2026-12-02): البيانات من assets/names/names.json
// (يولّدها tool/names/build_names.py). جزء بلا Flutter عدا تحميل الأصل.
import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

class NameEntry {
  final int n;
  final String ar;
  final String tr;
  final Map<String, String> _meaning;

  /// الاسم مشكولًا كاملًا (يوم 14) للعرض الكبير؛ وإلا [ar].
  final String voc;
  const NameEntry(this.n, this.ar, this.tr, this._meaning, {String? voc}) : voc = voc ?? ar;

  /// معنى الاسم بلغة [lang] (ar/en/ms/id)، وإلا الإنجليزية ثم العربية.
  String meaning(String lang) => _meaning[lang] ?? _meaning['en'] ?? _meaning['ar'] ?? '';

  String get meaningAr => _meaning['ar'] ?? '';
}

class NamesData {
  final List<NameEntry> names;
  const NamesData(this.names);

  static NamesData parse(String json) {
    final j = jsonDecode(json) as Map<String, dynamic>;
    return NamesData([
      for (final e in j['names'] as List)
        NameEntry(
          e['n'] as int,
          e['ar'] as String,
          e['tr'] as String,
          {for (final m in (e['m'] as Map).entries) m.key as String: m.value as String},
          voc: e['v'] as String?,
        ),
    ]);
  }

  /// اسم اليوم: يتبدّل كل يوم ويدور على التسعة والتسعين.
  NameEntry ofDay(DateTime d) {
    final doy = DateTime(d.year, d.month, d.day).difference(DateTime(d.year, 1, 1)).inDays;
    return names[(doy + d.year * 7) % names.length];
  }

  /// بحث بالاسم العربي (بلا تشكيل) أو اللاتيني أو المعنى بلغة [lang].
  List<NameEntry> search(String q, String lang) {
    final s = _fold(q);
    if (s.isEmpty) return names;
    return [
      for (final e in names)
        if (_fold(e.ar).contains(s) ||
            _fold(e.tr).contains(s) ||
            _fold(e.meaning(lang)).contains(s) ||
            _fold(e.meaningAr).contains(s))
          e,
    ];
  }

  static String _fold(String t) => t
      .toLowerCase()
      .replaceAll(RegExp('[ً-ْٰـ\'’-]'), '')
      .replaceAll(RegExp('[أإآ]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .trim();
}

class NamesRepository {
  NamesRepository._();
  static final NamesRepository instance = NamesRepository._();
  Future<NamesData>? _data;

  Future<NamesData> load() =>
      _data ??= rootBundle.loadString('assets/names/names.json').then(NamesData.parse);
}
