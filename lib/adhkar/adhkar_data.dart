// أذكار الصباح والمساء (طلب أنس 2026-12-01). النص العربي والترجمة الإنجليزية
// منسوخان حرفيًا من "حصن المسلم" (سعيد بن علي بن وهف القحطاني، الفصل 27) عن
// الواجهة البرمجية الرسمية لموقع hisnmuslim.com، دون أي تعديل. صيغة المساء
// موجودة داخل كل ذكر كما وردت في المصدر ("وإذا أمسى قال...").
// ترجمات الملايو والإندونيسية: لا مصدر رسمي قابل للتنزيل لها بعد، فلا تُكتب
// (القاعدة: لا ترجمة آلية). تُضاف لاحقًا بملف الأصول نفسه (مفتاح `ms` و`id`).
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

enum AdhkarKind { morning, evening }

class Dhikr {
  final int id;

  /// عدد التكرار الوارد بالمصدر.
  final int repeat;
  final String ar;

  /// الترجمات حسب رمز اللغة (en فقط حاليًا).
  final Map<String, String> translations;
  const Dhikr({
    required this.id,
    required this.repeat,
    required this.ar,
    this.translations = const {},
  });

  String? translation(String lang) {
    final t = translations[lang];
    return t == null || t.trim().isEmpty ? null : t.trim();
  }
}

class AdhkarRepository {
  AdhkarRepository._();
  static final AdhkarRepository instance = AdhkarRepository._();

  static const String asset = 'assets/adhkar/morning_evening.json';
  static const List<String> translatedLangs = ['en'];

  Future<List<Dhikr>>? _cache;

  @visibleForTesting
  void putForTest(List<Dhikr> d) => _cache = Future.value(d);

  Future<List<Dhikr>> load() => _cache ??= () async {
        final raw = await rootBundle.loadString(asset);
        return parse(raw);
      }();

  static List<Dhikr> parse(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    return [
      for (final e in j['items'] as List)
        Dhikr(
          id: (e['id'] as num).toInt(),
          repeat: (e['repeat'] as num).toInt().clamp(1, 1000),
          ar: (e['ar'] as String).trim(),
          translations: {
            for (final l in const ['en', 'ms', 'id'])
              if (e[l] is String && (e[l] as String).trim().isNotEmpty) l: (e[l] as String).trim(),
          },
        ),
    ];
  }
}
