import 'package:flutter/foundation.dart';

import '../data/quran_database.dart';
import 'quran_matcher.dart';

/// نسخة وحيدة من [QuranMatcher] مبنية من قاعدة البيانات المحلية (lazy).
/// البناء بياخد أجزاء من الثانية (فهرس ~270 ألف حرف) ومرة وحدة بس.
class QuranMatcherService {
  QuranMatcherService._();
  static final QuranMatcherService instance = QuranMatcherService._();

  Future<QuranMatcher>? _matcher;

  Future<QuranMatcher> get matcher => _matcher ??= _build();

  Future<QuranMatcher> _build() async {
    final ayahs = await QuranDatabase.instance.matchableAyahs();
    final sw = Stopwatch()..start();
    final m = QuranMatcher.build(ayahs);
    debugPrint('[QuranMatcher] built in ${sw.elapsedMilliseconds}ms '
        '(${m.ayahCount} ayahs, ${m.corpusLength} letters)');
    return m;
  }
}
