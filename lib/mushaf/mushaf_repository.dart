// مصدر بيانات "مصحفي" بالتطبيق (يوم 11): الفهرس بيتبنى **مرة وحدة** بـ isolate من
// ملف الأصول المضغوط نفسه تبع يوم 2 (offline، وما بيستنى تعبية قاعدة البيانات
// بأول فتح)، والتفسير من قاعدة البيانات وقت ما ينطلب بس. النص المجهّز للخط
// (KfgqpcCompat) بكاش لكل صفحة. العلامات بملف JSON محلي.
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';

import '../data/quran_database.dart';
import '../overlay/ayah_font.dart';
import 'mushaf_bookmarks.dart';
import 'mushaf_data.dart';

class MushafRepository {
  MushafRepository._();
  static final MushafRepository instance = MushafRepository._();

  Future<MushafIndex>? _index;

  /// للاختبارات (اللقطات): فهرس جاهز بدل الأصول.
  @visibleForTesting
  set indexForTest(MushafIndex? i) => _index = i == null ? null : Future.value(i);

  Future<MushafIndex> index() => _index ??= _load();

  static Future<MushafIndex> _load() async {
    final data = await rootBundle.load('assets/quran/quran_data.json.gz');
    final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    // فك الضغط والـ JSON والتجميع على isolate (ما بيعلّق الواجهة).
    return Isolate.run(() {
      final j = jsonDecode(utf8.decode(GZipCodec().decode(bytes))) as Map<String, dynamic>;
      final idx = MushafIndex.fromSeedJson(j);
      // مفاتيح البحث كمان هون، عشان أول بحث يكون فوري.
      idx.simpleTexts.length;
      return idx;
    });
  }

  final Map<int, List<String>> _prepared = {};

  /// نص آيات الصفحة جاهز لخط مصحف المدينة (KFGQPC). بكاش.
  List<String> preparedTexts(MushafPage page) => _prepared[page.number] ??= [
        for (final a in page.ayahs) AyahFont.kfgqpcHafs.prepare(a.text),
      ];

  final Map<int, String> _tafsir = {};

  /// التفسير الميسر للآية (من قاعدة البيانات).
  Future<String?> tafsir(int surah, int ayah) async {
    final k = surah * 1000 + ayah;
    final c = _tafsir[k];
    if (c != null) return c;
    final a = await QuranDatabase.instance.ayahAt(surah, ayah);
    if (a == null) return null;
    return _tafsir[k] = a.tafsirMuyassar;
  }

  // ---- العلامات ----

  final ValueNotifier<MushafBookmarks> bookmarks = ValueNotifier(MushafBookmarks.empty);
  MushafBookmarkStore? _store;
  Future<void>? _loaded;

  @visibleForTesting
  set storeForTest(MushafBookmarkStore s) {
    _store = s;
    _loaded = null;
  }

  Future<MushafBookmarkStore> _bookStore() async {
    final s = _store;
    if (s != null) return s;
    final dir = await getApplicationSupportDirectory();
    return _store = MushafBookmarkStore(File('${dir.path}/mushaf_bookmarks.json'));
  }

  Future<void> loadBookmarks() => _loaded ??= () async {
        bookmarks.value = await (await _bookStore()).load();
      }();

  Future<void> _save() async {
    try {
      await (await _bookStore()).save(bookmarks.value);
    } catch (_) {}
  }

  Future<void> savePage(int page) async {
    bookmarks.value = bookmarks.value.savePage(page);
    await _save();
  }

  Future<void> clearSaved() async {
    bookmarks.value = bookmarks.value.clearSaved();
    await _save();
  }

  Future<void> toggleMark(MushafAyah a) async {
    bookmarks.value = bookmarks.value.toggleMark(a.surah, a.ayah, a.page);
    await _save();
  }

  /// آخر صفحة انفتحت (بدون كتابة مع كل تقليبة: الحفظ بيصير لما يطلع).
  void visit(int page) => bookmarks.value = bookmarks.value.visit(page);

  Future<void> flush() => _save();
}
