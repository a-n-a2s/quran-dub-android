// بيانات أذكار الصباح والمساء: سلامة الملف، وأن الترجمة الإنجليزية حرفية من المصدر
// ولا ترجمة آلية للملايو أو الإندونيسية.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_dub/adhkar/adhkar_data.dart';

void main() {
  final items = AdhkarRepository.parse(File('assets/adhkar/morning_evening.json').readAsStringSync());

  test('٢٤ ذكرًا بمعرّفات مرتبة وتكرار صحيح ونص عربي وترجمة إنجليزية', () {
    expect(items.length, 24);
    expect(items.first.id, 75);
    expect(items.last.id, 98);
    for (final d in items) {
      expect(d.ar, isNotEmpty, reason: '${d.id}');
      expect(d.repeat, greaterThanOrEqualTo(1));
      expect(d.translation('en'), isNotNull, reason: '${d.id}');
    }
    expect(items.where((d) => d.repeat == 100).length, 3);
  });

  test('لا ترجمة للملايو والإندونيسية بدون مصدر رسمي', () {
    for (final d in items) {
      expect(d.translation('ms'), isNull);
      expect(d.translation('id'), isNull);
    }
  });

  test('آية الكرسي أول الأذكار', () {
    expect(items.first.ar, contains('الْحَيُّ الْقَيُّومُ'));
    expect(items.first.translation('en'), contains('Ever-Living'));
  });
}
