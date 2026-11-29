// مصادر الترجمات المضمّنة بالتطبيق وتحميلها (يوم 12). كل الملفات في
// assets/quran/translations/ منسوخة حرفيًا من QuranEnc.com (التفاصيل والبصمات
// في assets/quran/SOURCES.md و translations/manifest.json). التحميل عند الحاجة
// فقط (فك gzip + JSON في isolate)، ثم يبقى في الذاكرة.
import 'dart:convert';
import 'dart:io' show gzip;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../overlay/overlay_translation.dart';

enum TranslationKind { ayah, tafsir }

/// مصدر ترجمة واحد مضمّن.
class TranslationSource {
  final String key;
  final String lang;
  final TranslationKind kind;

  /// المترجم أو الجهة المصدِرة (كما في المصدر).
  final String by;

  /// اسم التفسير المترجَم (لترجمات التفسير فقط).
  final String? tafsirName;
  final String? version;

  const TranslationSource({
    required this.key,
    required this.lang,
    required this.kind,
    required this.by,
    this.tafsirName,
    this.version,
  });

  String get asset => 'assets/quran/translations/$key.json.gz';
  String get url => 'https://quranenc.com/en/browse/$key';

  /// سطر الإسناد المختصر تحت النص ("Saheeh International • QuranEnc.com").
  String get credit => [
        tafsirName ?? by,
        if (version != null) 'v$version',
        'QuranEnc.com',
      ].join(' • ');
}

/// المصادر المعتمدة (قرار يوم 12؛ الجدول في SOURCES.md).
class TranslationCatalog {
  TranslationCatalog._();

  static const List<TranslationSource> all = [
    TranslationSource(
      key: 'english_saheeh',
      lang: 'en',
      kind: TranslationKind.ayah,
      by: 'Saheeh International (Noor International Center)',
      version: '1.1.2',
    ),
    TranslationSource(
      key: 'indonesian_affairs',
      lang: 'id',
      kind: TranslationKind.ayah,
      by: 'Kementerian Agama RI (Kemenag)',
      version: '1.0.1',
    ),
    TranslationSource(
      key: 'malay_basumayyah',
      lang: 'ms',
      kind: TranslationKind.ayah,
      by: 'Abdullah Muhammad Basmeih',
    ),
    TranslationSource(
      key: 'english_mokhtasar',
      lang: 'en',
      kind: TranslationKind.tafsir,
      by: 'Markaz Tafsir',
      tafsirName: 'Al-Mukhtasar fi Tafsir al-Qur’an',
    ),
    TranslationSource(
      key: 'indonesian_mokhtasar',
      lang: 'id',
      kind: TranslationKind.tafsir,
      by: 'Markaz Tafsir',
      tafsirName: 'Al-Mukhtaṣar fī Tafsīr Al-Qur’ān',
    ),
  ];

  static TranslationSource? ayahFor(String lang) =>
      _find(lang, TranslationKind.ayah);

  /// null = لا توجد ترجمة تفسير موثوقة لهذه اللغة (الملايوية حاليًا).
  static TranslationSource? tafsirFor(String lang) =>
      _find(lang, TranslationKind.tafsir);

  static TranslationSource? _find(String lang, TranslationKind k) {
    for (final s in all) {
      if (s.lang == lang && s.kind == k) return s;
    }
    return null;
  }
}

/// نص ترجمة محمّل: 6236 نصًّا بترتيب المصحف + الحواشي (رقم تسلسلي ← نص).
class TranslationData {
  final TranslationSource source;
  final List<String> texts;
  final Map<int, String> footnotes;
  const TranslationData(this.source, this.texts, this.footnotes);

  String? at(int surah, int ayah) {
    final i = ayahIndex(surah, ayah);
    return i == null || i >= texts.length ? null : texts[i];
  }

  String? footnoteAt(int surah, int ayah) {
    final i = ayahIndex(surah, ayah);
    return i == null ? null : footnotes[i];
  }
}

({List<String> texts, Map<int, String> footnotes}) _decode(Uint8List bytes) {
  final j = jsonDecode(utf8.decode(gzip.decode(bytes))) as Map<String, dynamic>;
  final texts = [for (final t in j['t'] as List) t as String];
  final fn = <int, String>{};
  (j['fn'] as Map?)?.forEach((k, v) {
    final i = int.tryParse('$k');
    if (i != null && v is String) fn[i] = v;
  });
  return (texts: texts, footnotes: fn);
}

class TranslationRepository {
  TranslationRepository._();
  static final TranslationRepository instance = TranslationRepository._();

  final Map<String, Future<TranslationData>> _cache = {};

  /// أسماء السور اللاتينية (لغة ← رقم ← اسم). تُملأ من قاعدة البيانات
  /// (`SurahNames`) قبل الاستعمال.
  Map<String, Map<int, String>> surahNames = const {};

  /// للاختبارات: بيانات جاهزة بدل الأصول.
  @visibleForTesting
  void putForTest(TranslationData d) => _cache[d.source.key] = Future.value(d);

  Future<TranslationData> load(TranslationSource s) => _cache[s.key] ??= () async {
        final bd = await rootBundle.load(s.asset);
        final bytes = bd.buffer.asUint8List(bd.offsetInBytes, bd.lengthInBytes);
        final r = await compute(_decode, bytes);
        return TranslationData(s, r.texts, r.footnotes);
      }();

  Future<TranslationData?> ayah(String lang) async {
    final s = TranslationCatalog.ayahFor(lang);
    return s == null ? null : load(s);
  }

  Future<TranslationData?> tafsir(String lang) async {
    final s = TranslationCatalog.tafsirFor(lang);
    return s == null ? null : load(s);
  }

  /// النصوص اللازمة لاختيارات [t] (للمعاينة والتصدير).
  Future<OverlayTranslationTexts> textsFor(OverlayTranslation t) async {
    final ayah = <String, List<String>>{};
    final tafsir = <String, List<String>>{};
    final names = <String, String>{};
    if (t.ayah != null) {
      final d = await this.ayah(t.ayah!);
      if (d != null) ayah[t.ayah!] = d.texts;
    }
    if (t.tafsir != null) {
      final d = await this.tafsir(t.tafsir!);
      if (d != null) {
        tafsir[t.tafsir!] = d.texts;
        names[t.tafsir!] = d.source.tafsirName ?? d.source.by;
      }
    }
    return OverlayTranslationTexts(
      ayah: ayah,
      tafsir: tafsir,
      tafsirNames: names,
      surahNames: surahNames,
    );
  }
}
