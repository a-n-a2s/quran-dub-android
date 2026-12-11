// يوم 13: صفحة المصادر — بياناتها من TranslationCatalog ومطابقة لـ manifest.json
// (شرط QuranEnc: المصدر ورقم الإصدار)، وكل مفاتيح الوصف موجودة بالأربع لغات.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_dub/l10n/strings_table.dart';
import 'package:quran_dub/sources/app_sources.dart';
import 'package:quran_dub/translations/translation_repository.dart';

void main() {
  final manifest = (jsonDecode(File('assets/quran/translations/manifest.json').readAsStringSync()) as List)
      .cast<Map<String, dynamic>>();

  test('كل ترجمة في الكتالوج موجودة في manifest بنفس الإصدار والرابط', () {
    for (final t in TranslationCatalog.all) {
      final m = manifest.firstWhere((e) => e['key'] == t.key);
      expect(m['version'], t.version, reason: t.key);
      expect(m['url'], t.url, reason: t.key);
      expect(m['lang'], t.lang, reason: t.key);
    }
  });

  test('صفحة المصادر تعرض كل ترجمات الكتالوج بإصدارها وQuranEnc', () {
    final src = appSources();
    for (final t in TranslationCatalog.all) {
      final s = src.firstWhere((e) => e.url == t.url);
      expect(s.version, t.version);
      expect(s.via, 'QuranEnc.com');
      expect(s.lang, t.lang);
    }
    expect(src.where((s) => s.group == SourceGroup.quran).length, 2);
    expect(src.any((s) => s.name.contains('quran-asr-tiny') && s.license == 'MIT'), isTrue);
  });

  test('كل مفاتيح الوصف واللغات موجودة في جدول النصوص', () {
    for (final s in appSources()) {
      expect(kStrings.containsKey(s.descKey), isTrue, reason: s.descKey);
      if (s.lang != null) expect(kStrings.containsKey('src.lang.${s.lang}'), isTrue);
    }
  });
}
