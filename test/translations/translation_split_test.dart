// طلب أنس 2026-11-29: لما الآية تنقسم، الترجمة بتنقسم معها: كل جزء قطعته من
// نص المصدر نفسه. الخط الأحمر: القطع لو انحطّت ورا بعض = نص المصدر كامل
// (ولا كلمة بتتغيّر أو بتنحذف أو بتتكرّر)، وما في قطع بنص كلمة.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_dub/editor/segment_edits.dart';
import 'package:quran_dub/overlay/overlay_translation.dart';
import 'package:quran_dub/pipeline/quran_text_source.dart';
import 'package:quran_dub/pipeline/recitation_segment.dart';
import 'package:quran_dub/pipeline/segment_builder.dart';
import 'package:quran_dub/translations/translation_repository.dart';

List<String> _texts(String asset) {
  final d = jsonDecode(utf8.decode(gzip.decode(File(asset).readAsBytesSync())));
  return ((d as Map)['t'] as List).cast<String>();
}

String _squash(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();

void main() {
  const splits = <List<double>>[
    [0, 0.5, 1],
    [0, 0.3, 0.7, 1],
    [0, 0.2, 0.45, 0.8, 1],
    [0, 0.12, 1],
    [0, 0.9, 1],
  ];

  test('كل الآيات بكل المصادر: القطع = النص كامل، بدون قطع كلمة', () {
    for (final src in TranslationCatalog.all) {
      final all = _texts(src.asset);
      var splitCount = 0;
      for (var i = 0; i < all.length; i++) {
        final t = translationForOverlay(all[i]);
        for (final b in splits) {
          final n = b.length - 1;
          final pieces = [
            for (var k = 0; k < n; k++) translationPiece(t, b[k], b[k + 1], n),
          ];
          if (pieces.any((p) => p == null)) {
            // يا كلهم null (النص قصير) يا ولا واحد.
            expect(pieces.every((p) => p == null), isTrue, reason: '${src.key} #$i');
            continue;
          }
          splitCount++;
          expect(_squash(pieces.where((p) => p!.isNotEmpty).join(' ')), _squash(t),
              reason: '${src.key} #$i $b');
          for (var k = 1; k < n; k++) {
            final at = translationBoundary(t, b[k]);
            if (at <= 0 || at >= t.length) continue;
            // الحد عند مسافة أو بعدها: ما في حرفين غير مسافة على جانبيه.
            final before = t[at - 1], after = t[at];
            expect(before == ' ' || after == ' ' || after == '\n', isTrue,
                reason: '${src.key} #$i cut="${t.substring(0, at)}|"');
          }
        }
      }
      expect(splitCount, greaterThan(20000), reason: src.key);
    }
  });

  test('ما بينقطع جوّا قوسين لو في حد براهم', () {
    const t = 'Allah - there is no deity except Him, the Ever-Living, the Sustainer of '
        '[all] existence. Neither drowsiness overtakes Him nor sleep. To Him belongs '
        'whatever is in the heavens and whatever is on the earth [i.e., all of it, '
        'without exception, belongs to Him].';
    for (var f = 0.05; f < 1; f += 0.05) {
      final at = translationBoundary(t, f);
      var depth = 0;
      for (var i = 0; i < at; i++) {
        if (t[i] == '[') depth++;
        if (t[i] == ']') depth--;
      }
      expect(depth, 0, reason: 'f=$f "${t.substring(0, at)}|"');
    }
    // نسبة قريبة من الجملة الأولى → بعد النقطة.
    expect(t.substring(0, translationBoundary(t, 0.3)).trimRight(), endsWith('existence.'));
  });

  test('نطاق غير معروف أو آية بجزء واحد = الترجمة كاملة (null)', () {
    final t = 'x ' * 100;
    expect(translationPiece(t, null, 0.5, 2), isNull);
    expect(translationPiece(t, 0, 1, 2), isNull);
    expect(translationPiece(t, 0, 0.5, 1), isNull);
    expect(translationPiece('Short text.', 0, 0.5, 2), isNull);
  });

  group('موقع الجزء بالآية', () {
    late QuranTextSource text;
    setUpAll(() => text = QuranTextSource.fromSeedFile('assets/quran/quran_data.json.gz'));

    test('التقسيم بالمحرر بيحفظ النطاقات متصلة من 0 لـ 1', () {
      final r = buildAyahReadingAtWords(text, 2, 255, [5, 12], start: 0, end: 30);
      expect(r.first.spanFrom, 0);
      expect(r.last.spanTo, 1);
      for (var i = 0; i + 1 < r.length; i++) {
        expect(r[i].spanTo, r[i + 1].spanFrom);
        expect(r[i].spanTo!, greaterThan(r[i].spanFrom!));
      }
      final back = RecitationSegment.fromJson(jsonDecode(jsonEncode(r[1].toJson())))!;
      expect(back.spanFrom, r[1].spanFrom);
      expect(back.spanTo, r[1].spanTo);
    });

    test('مشاريع قديمة بدون نطاق: بيتقدّر من عدد الكلمات', () {
      final r = buildAyahReadingAtWords(text, 2, 255, [10], start: 0, end: 30);
      final legacy = [
        for (final s in r)
          RecitationSegment.fromJson(
              (s.toJson()..remove('span_from')..remove('span_to')))!,
      ];
      expect(legacy.first.spanFrom, isNull);
      final filled = fillTranslationSpans(legacy);
      expect(filled.first.spanFrom, 0);
      expect(filled.last.spanTo, 1);
      final words = RegExp(r'\S+').allMatches(text.ayah(2, 255)!.uthmani).length;
      expect(filled.first.spanTo, closeTo(10 / words, 1e-9));
      // اللي إلها نطاق ما بتتغيّر.
      expect(fillTranslationSpans(r).map((s) => s.spanTo), r.map((s) => s.spanTo));
    });
  });

  test('ayahSplit: الافتراضي مقسومة، ومشاريع يوم 12 (بدون الحقل) مقسومة', () {
    expect(const OverlayTranslation(ayah: 'en').ayahSplit, isTrue);
    expect(OverlayTranslation.fromJson({'ayah': 'en'}).ayahSplit, isTrue);
    const full = OverlayTranslation(ayah: 'en', ayahSplit: false);
    expect(OverlayTranslation.fromJson(jsonDecode(jsonEncode(full.toJson()))), full);
    expect(full == const OverlayTranslation(ayah: 'en'), isFalse);
  });
}
