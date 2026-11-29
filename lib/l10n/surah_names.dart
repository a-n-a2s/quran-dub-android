// أسماء السور حسب لغة الواجهة (يوم 12): الاسم العربي بالعربية، والنقحرة
// اللاتينية الشائعة (Al-Fatihah، Al-Baqarah…) من assets/quran/translations/
// surah_names.json (Quran.com) باللغات اللاتينية، والاحتياط نقحرة Tanzil
// (`name_transliteration`). أسماء السور أعلام، فلا تُترجم معانيها هنا.
import 'dart:convert';

import 'package:flutter/services.dart';

import '../data/models/surah.dart';
import '../data/quran_database.dart';
import 'app_lang.dart';

class SurahNames {
  SurahNames._();
  static final SurahNames instance = SurahNames._();

  Map<int, Surah> _byNumber = const {};
  List<String> _latin = const [];
  Future<void>? _loading;

  bool get isLoaded => _byNumber.isNotEmpty;

  /// للاختبارات واللقطات: أسماء جاهزة بلا قاعدة بيانات.
  void setForTest(List<Surah> surahs, {List<String> latin = const []}) {
    _byNumber = {for (final s in surahs) s.number: s};
    _latin = latin;
  }

  Future<void> ensureLoaded() => _loading ??= () async {
        try {
          final j = jsonDecode(await rootBundle.loadString('assets/quran/translations/surah_names.json'));
          _latin = [for (final n in (j['names'] as List)) n as String];
        } catch (_) {}
        try {
          final all = await QuranDatabase.instance.allSurahs();
          _byNumber = {for (final s in all) s.number: s};
        } catch (_) {
          _loading = null;
        }
      }();

  /// الاسم اللاتيني الشائع للسورة [n] (1..114).
  String? latin(int n) {
    if (n >= 1 && n <= _latin.length) return _latin[n - 1];
    return _byNumber[n]?.nameTransliteration;
  }

  /// كل الأسماء اللاتينية (رقم ← اسم) لعنصر اسم السورة المترجم. الأسماء نفسها
  /// في اللغات الثلاث.
  Map<int, String> latinNames(String lang) => {
        for (var n = 1; n <= 114; n++)
          if (latin(n) case final v?) n: v,
      };

  Surah? surah(int n) => _byNumber[n];

  /// الاسم المعروض بلغة الواجهة (أو null لو لم تُحمَّل البيانات بعد).
  String? name(int n, AppLang lang) {
    if (lang != AppLang.ar) return latin(n);
    return _byNumber[n]?.nameArabic;
  }

  String displayName(Surah s, AppLang lang) =>
      lang == AppLang.ar ? s.nameArabic : (latin(s.number) ?? s.nameTransliteration);
}
