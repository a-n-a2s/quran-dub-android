// بيانات الأدعية: سلامة الملف المولَّد، وتغطية فصول «حصن المسلم» بلا تكرار،
// وأن الأدعية القرآنية مطابقة حرفيًا لنص المصحف بالتطبيق، وأن لا ترجمة آلية.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_dub/duas/duas_data.dart';

final _arabic = RegExp(r'[؀-ۿ]');

void main() {
  final raw = File('assets/duas/duas.json').readAsStringSync();
  final data = DuasData.parse(raw);
  final json = jsonDecode(raw) as Map<String, dynamic>;

  test('١٨ خانة بمعرّفات فريدة وأيقونات', () {
    expect(data.categories.length, 18);
    expect({for (final c in data.categories) c.id}.length, 18);
    for (final c in data.categories) {
      expect(c.icon, isNotEmpty);
      expect(c.groups, isNotEmpty, reason: c.id);
    }
  });

  test('كل فصول حصن المسلم (١–١٣٢ عدا ٢٧) بخانة واحدة بالضبط', () {
    final seen = <int>[];
    for (final c in data.categories) {
      for (final g in c.groups) {
        seen.add(g.id);
      }
    }
    expect(seen.length, seen.toSet().length, reason: 'فصل بأكثر من خانة');
    final expected = {for (var i = 1; i <= 132; i++) i}..remove(27);
    expect(seen.toSet(), expected);
  });

  test('٢٤٣ دعاءً (بعد استثناء أذكار الصباح والمساء) بالعربية والإنجليزية والملايو والإندونيسية ومصدر الحديث', () {
    final items = [for (final c in data.categories) for (final g in c.groups) ...g.items];
    expect(items.length, 243);
    for (final d in items) {
      expect(d.ar, isNotEmpty, reason: d.id);
      expect(d.repeat, greaterThanOrEqualTo(1));
      for (final l in const ['en', 'ms', 'id']) {
        expect(d.translation(l), isNotNull, reason: '${d.id} $l');
        // الترجمة اللاتينية بلا حروف عربية (علامات الحواشي بأرقام لاتينية).
        expect(_arabic.hasMatch(d.translation(l)!), isFalse, reason: '${d.id} $l');
        expect(d.translation(l)!.contains(r'\n'), isFalse, reason: '${d.id} $l');
        expect(d.reference(l), isNotNull, reason: '${d.id} $l');
      }
      expect(d.translation('ar'), isNull);
    }
  });

  test('عناوين الفصول بالأربع لغات', () {
    for (final c in data.categories) {
      for (final g in c.groups) {
        for (final l in const ['ar', 'en', 'ms', 'id']) {
          expect(g.title(l), isNotEmpty, reason: '${g.id} $l');
        }
      }
    }
  });

  test('الأدعية القرآنية: آيات كاملة مطابقة لنص المصحف وترجماتها من QuranEnc', () {
    final q = jsonDecode(utf8.decode(GZipCodec().decode(File('assets/quran/quran_data.json.gz').readAsBytesSync())))
        as Map<String, dynamic>;
    final text = <int, String>{
      for (final a in q['ayahs'] as List) (a['s'] as int) * 1000 + (a['a'] as int): a['t'] as String,
    };
    final quranItems = [for (final c in data.categories) ...c.quranItems];
    expect(quranItems.length, (json['quran'] as List).length);
    expect(quranItems.length, greaterThanOrEqualTo(20));
    for (final d in quranItems) {
      expect(d.quran, isTrue);
      final joined = [
        for (var a = d.ayah!; a <= d.toAyah!; a++) text[d.surah! * 1000 + a]!,
      ].join(' ');
      expect(d.ar, joined.replaceAll(RegExp(r'\s+'), ' ').trim(), reason: d.id);
      for (final l in const ['en', 'ms', 'id']) {
        expect(d.translation(l), isNotNull, reason: '${d.id} $l');
      }
      expect(d.reference('en'), isNull);
    }
  });

  test('الأدعية المكرّرة بحسب المصدر (٣ و٧ و١٠ مرات…) محفوظة', () {
    final items = [for (final c in data.categories) for (final g in c.groups) ...g.items];
    expect(items.where((d) => d.repeat > 1).length, greaterThanOrEqualTo(5));
    expect(items.every((d) => d.repeat <= 100), isTrue);
  });
}
