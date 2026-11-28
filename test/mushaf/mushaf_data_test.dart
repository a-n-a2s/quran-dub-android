import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_dub/mushaf/mushaf_bookmarks.dart';
import 'package:quran_dub/mushaf/mushaf_data.dart';

void main() {
  late MushafIndex idx;
  setUpAll(() {
    idx = MushafIndex.fromSeedFile('assets/quran/quran_data.json.gz');
  });

  test('604 صفحة، كل الآيات موزّعة بالترتيب، وبدون صفحة فاضية', () {
    expect(idx.pageCount, kMushafPages);
    expect(idx.surahs.length, 114);
    var n = 0;
    int? prev;
    for (final p in idx.pages) {
      expect(p.ayahs, isNotEmpty, reason: 'page ${p.number}');
      for (final a in p.ayahs) {
        expect(a.page, p.number);
        final k = a.surah * 1000 + a.ayah;
        if (prev != null) expect(k, greaterThan(prev));
        prev = k;
        n++;
      }
    }
    expect(n, 6236);
  });

  test('صفحات معروفة بمصحف المدينة', () {
    expect(idx.page(1).ayahs.length, 7); // الفاتحة
    expect(idx.page(2).ayahs.first.ref, '2:1');
    expect(idx.pageOf(2, 255), 42);
    expect(idx.surah(18).startPage, 293);
    expect(idx.surah(36).startPage, 440);
    expect(idx.surah(67).startPage, 562);
    expect(idx.surah(114).startPage, 604);
    expect(idx.page(604).ayahs.first.ref, '112:1');
    expect(idx.surah(2).meccan, isFalse);
    expect(idx.surah(1).meccan, isTrue);
    expect(idx.surah(1).name, 'الْفَاتِحَةِ');
    expect(idx.page(22).juz, 2);
    expect(idx.surahAtPage(42).number, 2);
  });

  test('قطع الصفحة: عنوان كل سورة بتبلّش + البسملة إلا الفاتحة والتوبة', () {
    final last = idx.page(604).blocks(idx.surah);
    final heads = last.whereType<SurahHeaderBlock>().map((h) => h.surah.number).toList();
    expect(heads, [112, 113, 114]);
    expect(last.whereType<SurahHeaderBlock>().every((h) => h.showBasmala), isTrue);
    expect(last.first, isA<SurahHeaderBlock>());
    final runs = last.whereType<AyahRunBlock>().toList();
    expect(runs.length, 3);
    expect(runs.first.ayahs.length, 4);
    final fatiha = idx.page(1).blocks(idx.surah);
    expect((fatiha.first as SurahHeaderBlock).showBasmala, isFalse);
    final tawba = idx.page(idx.surah(9).startPage).blocks(idx.surah);
    expect(tawba.whereType<SurahHeaderBlock>().single.showBasmala, isFalse);
    // صفحة بنص سورة: بدون عنوان.
    expect(idx.page(42).blocks(idx.surah).whereType<SurahHeaderBlock>(), isEmpty);
  });

  test('البحث: مرجع، أرقام عربية، اسم سورة، اسم + آية، نص', () {
    final s = idx.surahs;
    final r = parseMushafQuery('2:255', s) as RefQuery;
    expect((r.surah, r.ayah), (2, 255));
    final r2 = parseMushafQuery('٢:٢٥٥', s) as RefQuery;
    expect((r2.surah, r2.ayah), (2, 255));
    final r3 = parseMushafQuery('البقرة 255', s) as RefQuery;
    expect((r3.surah, r3.ayah), (2, 255));
    final r4 = parseMushafQuery('سورة الكهف آية ١٠', s) as RefQuery;
    expect((r4.surah, r4.ayah), (18, 10));
    expect((parseMushafQuery('الكهف', s) as SurahQuery).surahs.first, 18);
    expect((parseMushafQuery('كهف', s) as SurahQuery).surahs.first, 18);
    expect((parseMushafQuery('18', s) as SurahQuery).surahs, [18]);
    expect(parseMushafQuery('2:999', s), isNot(isA<RefQuery>()));
    expect(parseMushafQuery('  ', s), isA<EmptyQuery>());
    expect(parseMushafQuery('الله لا إله إلا هو الحي القيوم', s), isA<TextQuery>());
  });

  test('البحث بالنص: فرق الرسم (العالمين/ٱلۡعَٰلَمِينَ) والترتيب', () {
    final res = searchMushafText(idx, 'الحمد لله رب العالمين');
    expect(res.first.ref, '1:2');
    final kursi = searchMushafText(idx, 'الله لا اله الا هو الحي القيوم');
    expect(kursi.map((a) => a.ref), containsAll(['2:255', '3:2']));
    expect(searchMushafText(idx, 'ب'), isEmpty);
    expect(searchMushafText(idx, 'الله', limit: 10).length, 10);
  });

  test('العلامات: حفظ الصفحة، آخر صفحة، تعليم آية، JSON وملف تالف', () async {
    var b = MushafBookmarks.empty;
    expect(b.continuePage, isNull);
    b = b.visit(50);
    expect(b.continuePage, 50);
    b = b.savePage(42);
    expect(b.savedPage, 42);
    b = b.visit(60);
    expect(b.continuePage, 42); // المحفوظة أولى من آخر وحدة
    b = b.toggleMark(2, 255, 42);
    expect(b.isMarked(2, 255), isTrue);
    b = b.toggleMark(2, 255, 42);
    expect(b.isMarked(2, 255), isFalse);
    b = b.toggleMark(1, 1, 1).clearSaved();
    expect(b.continuePage, 60);
    final back = MushafBookmarks.fromJson(b.toJson());
    expect(back.lastPage, 60);
    expect(back.isMarked(1, 1), isTrue);
    expect(MushafBookmarks.fromJson({'saved_page': 9999}).savedPage, isNull);

    final dir = await Directory.systemTemp.createTemp('mushaf');
    addTearDown(() => dir.delete(recursive: true));
    final store = MushafBookmarkStore(File('${dir.path}/b.json'));
    expect((await store.load()).continuePage, isNull);
    await store.save(b.savePage(7));
    expect((await store.load()).savedPage, 7);
    await store.file.writeAsString('xx');
    expect((await store.load()).marks, isEmpty);
  });
}
