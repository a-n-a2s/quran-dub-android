// يوم 13: بيانات صفحة "مصادر النص والتفسير والترجمات" (الإعدادات).
//
// - الترجمات من [TranslationCatalog] نفسه (المترجم، الإصدار، الرابط)، وهو مطابق
//   لـ assets/quran/translations/manifest.json (اختبار test/sources يتحقق).
// - أسماء المصادر (Saheeh International، Tanzil…) تبقى كما هي؛ الوصف حولها
//   بمفاتيح جدول اللغات الأربع.
// - شرط QuranEnc: ذكر المصدر ورقم الإصدار وعدم التعديل.
import '../translations/translation_repository.dart';

enum SourceGroup { quran, translations, fonts, engine }

class AppSource {
  /// اسم المصدر كما هو (لا يُترجم).
  final String name;

  /// مفتاح وصف المصدر في جدول اللغات (قد يأخذ الوسيط {lang}).
  final String descKey;

  /// لغة الترجمة (للوسيط {lang})، أو null.
  final String? lang;
  final String? version;
  final String? license;
  final String? url;

  /// الجهة الناشرة/المصدر الوسيط (مثلًا QuranEnc.com).
  final String? via;
  final SourceGroup group;

  const AppSource({
    required this.name,
    required this.descKey,
    required this.group,
    this.lang,
    this.version,
    this.license,
    this.url,
    this.via,
  });
}

/// كل المصادر بالترتيب الذي تُعرض به.
List<AppSource> appSources() => [
      const AppSource(
        name: 'Tanzil — Quran Uthmani (Hafs)',
        descKey: 'src.quranText',
        group: SourceGroup.quran,
        license: 'CC BY 3.0',
        url: 'https://tanzil.net',
      ),
      const AppSource(
        name: 'التفسير الميسر — مجمع الملك فهد لطباعة المصحف الشريف',
        descKey: 'src.muyassar',
        group: SourceGroup.quran,
        license: 'CC BY 3.0 (Tanzil)',
        url: 'https://qurancomplex.gov.sa',
      ),
      for (final t in TranslationCatalog.all)
        AppSource(
          name: t.tafsirName == null ? t.by : '${t.tafsirName} — ${t.by}',
          descKey: t.kind == TranslationKind.ayah ? 'src.ayahTranslation' : 'src.tafsirTranslation',
          lang: t.lang,
          group: SourceGroup.translations,
          version: t.version,
          url: t.url,
          via: 'QuranEnc.com',
        ),
      const AppSource(
        name: 'Quran.com API v4',
        descKey: 'src.surahNames',
        group: SourceGroup.translations,
        url: 'https://quran.com',
      ),
      const AppSource(
        name: 'KFGQPC Hafs Uthmanic Script v0.18',
        descKey: 'src.fontKfgqpc',
        group: SourceGroup.fonts,
        license: 'KFGQPC EULA',
        url: 'https://qurancomplex.gov.sa',
      ),
      const AppSource(
        name: 'Amiri Quran • Amiri',
        descKey: 'src.fontAmiri',
        group: SourceGroup.fonts,
        license: 'SIL OFL 1.1',
        url: 'https://github.com/aliftype/amiri',
      ),
      const AppSource(
        name: 'IBM Plex Sans Arabic',
        descKey: 'src.fontUi',
        group: SourceGroup.fonts,
        license: 'SIL OFL 1.1',
        url: 'https://github.com/IBM/plex',
      ),
      const AppSource(
        name: 'Aref Ruqaa',
        descKey: 'src.fontLogo',
        group: SourceGroup.fonts,
        license: 'SIL OFL 1.1',
        url: 'https://github.com/alif-type/aref-ruqaa',
      ),
      const AppSource(
        name: 'quran-asr-tiny (Abdou)',
        descKey: 'src.asrModel',
        group: SourceGroup.engine,
        license: 'MIT',
        url: 'https://huggingface.co/Abdou/quran-asr-tiny',
      ),
      const AppSource(
        name: 'sherpa-onnx (k2-fsa)',
        descKey: 'src.asrEngine',
        group: SourceGroup.engine,
        license: 'Apache-2.0',
        url: 'https://github.com/k2-fsa/sherpa-onnx',
      ),
    ];
