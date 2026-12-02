// دليل الوضوء والصلاة والعمرة والحج (طلب أنس 2026-12-02): خطوات متسلسلة بحسب السنة،
// من assets/guide/guide.json (يولّده tool/guide/build_guide.py).
import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

class GuideStep {
  final String id;
  final String section;
  final Map<String, String> _title;
  final Map<String, String> _body;
  final String? duaAr;
  final Map<String, String> _duaT;
  final Map<String, String> _ref;
  const GuideStep(this.id, this.section, this._title, this._body, this.duaAr, this._duaT, this._ref);

  String title(String lang) => _title[lang] ?? _title['en'] ?? '';
  String body(String lang) => _body[lang] ?? _body['en'] ?? '';

  /// ترجمة الدعاء (للعربية لا ترجمة).
  String? duaTranslation(String lang) => lang == 'ar' ? null : _duaT[lang] ?? _duaT['en'];

  /// المصدر: بالعربية تخريج عربي، وبغيرها بالأحرف اللاتينية.
  String reference(String lang) => lang == 'ar' ? (_ref['ar'] ?? '') : (_ref['en'] ?? _ref['ar'] ?? '');

  bool get hasDua => duaAr != null;
}

class GuideData {
  final List<String> sections;
  final List<GuideStep> steps;
  const GuideData(this.sections, this.steps);

  List<GuideStep> of(String section) => [for (final s in steps) if (s.section == section) s];

  static GuideData parse(String json) {
    final j = jsonDecode(json) as Map<String, dynamic>;
    Map<String, String> m(Object? o) => {for (final e in (o as Map).entries) e.key as String: e.value as String};
    return GuideData([for (final s in j['sections'] as List) s as String], [
      for (final e in j['steps'] as List)
        GuideStep(
          e['id'] as String,
          e['sec'] as String,
          m(e['t']),
          m(e['b']),
          e['dua'] == null ? null : (e['dua'] as Map)['ar'] as String,
          e['dua'] == null ? const {} : m((e['dua'] as Map)['t']),
          m(e['ref']),
        ),
    ]);
  }
}

class GuideRepository {
  GuideRepository._();
  static final GuideRepository instance = GuideRepository._();
  Future<GuideData>? _data;

  Future<GuideData> load() => _data ??= rootBundle.loadString('assets/guide/guide.json').then(GuideData.parse);
}
