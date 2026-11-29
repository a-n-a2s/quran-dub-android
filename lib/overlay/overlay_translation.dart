// الترجمة فوق الفيديو (يوم 12، طلب أنس 2026-11-29). جزء صافي بدون Flutter.
//
// لكل عنصر نصّي خيار ترجمة مستقل ولغة مستقلة:
//  - الآية: **تبقى دائمًا بالعربي العثماني**، والترجمة سطر إضافي تحتها (عنصر
//    [OverlayElement.translation] بالكتلة).
//  - التفسير: العربي (الميسر) فقط، أو ترجمة التفسير فقط، أو الاثنان.
//  - اسم السورة ورقم الآية: بالعربي، أو بالحروف اللاتينية بلغة مختارة.
//  - اسم القارئ: كما كتبه المستخدم، أو اسمه بالحروف اللاتينية (يكتبه هو).
//
// النصوص نفسها تأتي من ملفات المصادر ([OverlayTranslationTexts])، ولا يُكتب
// هنا أي نص ترجمة. التقسيم (طلب أنس 2026-11-29): لما الآية تنقسم على أجزاء،
// ترجمة المعنى **بتنقسم معها** افتراضيًا ([OverlayTranslation.ayahSplit]): كل جزء
// بياخد قطعة من نص المصدر نفسه بنسبة موقعه بالآية، مقطوعة على حدود جملة أو فاصلة
// (وما بتنقطع جوّا قوسين). **ولا كلمة بتتغيّر أو بتنحذف**: القطع لو انحطّت ورا
// بعض = النص كامل ([translationPiece]). والمستخدم بيقدر يرجّعها كاملة تحت كل جزء.
// ترجمة التفسير بتتبع نمط التفسير العربي (مقسوم/كامل).

/// لغات الترجمة (رموز ISO): الإنجليزية، الإندونيسية، الملايوية.
const List<String> kTranslationLangs = ['en', 'id', 'ms'];

bool isTranslationLang(Object? v) => v is String && kTranslationLangs.contains(v);

/// كلمة "الآية" بكل لغة لاسم السورة المترجم ("Al-Baqarah • Verse 255").
const Map<String, String> kVerseWord = {'en': 'Verse', 'id': 'Ayat', 'ms': 'Ayat'};

/// كيف يظهر التفسير لما تتفعّل ترجمته.
enum TafsirTranslationMode {
  /// الترجمة فقط (بدل العربي).
  translationOnly,

  /// العربي ثم الترجمة تحته.
  both,
}

class OverlayTranslation {
  /// لغة ترجمة معنى الآية (null = مطفأة).
  final String? ayah;

  /// لغة ترجمة التفسير (null = التفسير العربي فقط).
  final String? tafsir;
  final TafsirTranslationMode tafsirMode;

  /// لغة اسم السورة ورقم الآية (null = بالعربي).
  final String? surahRef;

  /// اسم القارئ بالحروف اللاتينية بدل العربي.
  final bool reciterLatin;

  /// ترجمة الآية المقسومة: قطعة لكل جزء (true، الافتراضي) أو كاملة تحت كل جزء.
  final bool ayahSplit;

  const OverlayTranslation({
    this.ayah,
    this.tafsir,
    this.tafsirMode = TafsirTranslationMode.translationOnly,
    this.surahRef,
    this.reciterLatin = false,
    this.ayahSplit = true,
  });

  static const OverlayTranslation none = OverlayTranslation();

  bool get any => ayah != null || tafsir != null || surahRef != null || reciterLatin;

  /// اللغات المطلوب تحميل نصوصها.
  Set<String> get languages => {
        if (ayah != null) ayah!,
        if (tafsir != null) tafsir!,
        if (surahRef != null) surahRef!,
      };

  OverlayTranslation copyWith({
    String? ayah,
    bool clearAyah = false,
    String? tafsir,
    bool clearTafsir = false,
    TafsirTranslationMode? tafsirMode,
    String? surahRef,
    bool clearSurahRef = false,
    bool? reciterLatin,
    bool? ayahSplit,
  }) =>
      OverlayTranslation(
        ayah: clearAyah ? null : (ayah ?? this.ayah),
        tafsir: clearTafsir ? null : (tafsir ?? this.tafsir),
        tafsirMode: tafsirMode ?? this.tafsirMode,
        surahRef: clearSurahRef ? null : (surahRef ?? this.surahRef),
        reciterLatin: reciterLatin ?? this.reciterLatin,
        ayahSplit: ayahSplit ?? this.ayahSplit,
      );

  Map<String, Object?> toJson() => {
        if (ayah != null) 'ayah': ayah,
        if (tafsir != null) 'tafsir': tafsir,
        'tafsirMode': tafsirMode.name,
        if (surahRef != null) 'surahRef': surahRef,
        'reciterLatin': reciterLatin,
        'ayahSplit': ayahSplit,
      };

  static OverlayTranslation fromJson(Object? j) {
    if (j is! Map) return none;
    final m = j['tafsirMode'];
    return OverlayTranslation(
      ayah: isTranslationLang(j['ayah']) ? j['ayah'] as String : null,
      tafsir: isTranslationLang(j['tafsir']) ? j['tafsir'] as String : null,
      tafsirMode: TafsirTranslationMode.values
          .firstWhere((e) => e.name == m, orElse: () => TafsirTranslationMode.translationOnly),
      surahRef: isTranslationLang(j['surahRef']) ? j['surahRef'] as String : null,
      reciterLatin: j['reciterLatin'] == true,
      // ناقص (مشاريع يوم 12) = مقسومة، زي الافتراضي الجديد.
      ayahSplit: j['ayahSplit'] != false,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is OverlayTranslation &&
      other.ayah == ayah &&
      other.tafsir == tafsir &&
      other.tafsirMode == tafsirMode &&
      other.surahRef == surahRef &&
      other.reciterLatin == reciterLatin &&
      other.ayahSplit == ayahSplit;

  @override
  int get hashCode =>
      Object.hash(ayah, tafsir, tafsirMode, surahRef, reciterLatin, ayahSplit);

  @override
  String toString() => [
        if (ayah != null) 'ترجمة الآية $ayah',
        if (tafsir != null) 'ترجمة التفسير $tafsir (${tafsirMode.name})',
        if (surahRef != null) 'اسم السورة $surahRef',
        if (reciterLatin) 'القارئ لاتيني',
        if (ayah != null && !ayahSplit) 'ترجمة الآية كاملة تحت كل جزء',
      ].join('، ');
}

/// عدد آيات كل سورة (حفص، 6236): لتحويل (سورة، آية) إلى رقم تسلسلي بملفات
/// الترجمة (بترتيب المصحف). الاختبار يقارنه بملف المصحف.
const List<int> kAyahCounts = [
  7, 286, 200, 176, 120, 165, 206, 75, 129, 109, 123, 111, 43, 52, 99, 128, 111, 110, 98, 135, //
  112, 78, 118, 64, 77, 227, 93, 88, 69, 60, 34, 30, 73, 54, 45, 83, 182, 88, 75, 85, //
  54, 53, 89, 59, 37, 35, 38, 29, 18, 45, 60, 49, 62, 55, 78, 96, 29, 22, 24, 13, //
  14, 11, 11, 18, 12, 12, 30, 52, 52, 44, 28, 28, 20, 56, 40, 31, 50, 40, 46, 42, //
  29, 19, 36, 25, 22, 17, 19, 26, 30, 20, 15, 21, 11, 8, 8, 19, 5, 8, 8, 11, //
  11, 8, 3, 9, 5, 4, 7, 3, 6, 3, 5, 4, 5, 6,
];

final List<int> _starts = () {
  final out = <int>[];
  var acc = 0;
  for (final c in kAyahCounts) {
    out.add(acc);
    acc += c;
  }
  return out;
}();

/// الرقم التسلسلي (0..6235) للآية، أو null لو خارج النطاق.
int? ayahIndex(int surah, int ayah) {
  if (surah < 1 || surah > 114) return null;
  if (ayah < 1 || ayah > kAyahCounts[surah - 1]) return null;
  return _starts[surah - 1] + ayah - 1;
}

/// نص الترجمة للعرض فوق الفيديو: نفس نص المصدر حرفيًا، مع إخفاء **أرقام
/// الحواشي** فقط (`[12]`) ورقم الآية في أول النص (`255. `)، لأن الحواشي لا
/// تظهر فوق الفيديو ورقم الآية معروض أصلًا. لا تُحذف أي كلمة.
String translationForOverlay(String s) {
  var t = s.replaceAll(RegExp(r'\[\d+\]'), '');
  t = t.replaceFirst(RegExp(r'^\s*\d+\s*\.\s*'), '');
  // مسافتان متتاليتان (بعد إخفاء رقم حاشية بين كلمتين) ← مسافة واحدة.
  return t.replaceAll(RegExp(r'[ \t]{2,}'), ' ').trim();
}

/// حد بنص الترجمة [t] قريب من النسبة [frac] (0..1) من طوله: بعد علامة نهاية
/// جملة (. ! ? ; :) لو في وحدة قريبة، وإلا بعد فاصلة، وإلا عند مسافة. **ما
/// بينقطع جوّا قوسين** (`( )` و`[ ]`: إضافات المترجم زي "[i.e., ...]")، ولا
/// بنص كلمة أبدًا. نفس [frac] = نفس الحد دايمًا، فالأجزاء المتتالية بتتشارك
/// الحد بدون تكرار ولا نقص.
int translationBoundary(String t, double frac) {
  if (frac <= 0 || t.isEmpty) return 0;
  if (frac >= 1) return t.length;
  final target = (frac * t.length).round().clamp(0, t.length);
  // عمق الأقواس عند كل موقع (قبل الحرف).
  final depth = List<int>.filled(t.length + 1, 0);
  var d = 0;
  for (var i = 0; i < t.length; i++) {
    depth[i] = d;
    final c = t[i];
    if (c == '(' || c == '[') d++;
    if ((c == ')' || c == ']') && d > 0) d--;
  }
  depth[t.length] = d;
  final win = t.length * 0.25 < 30 ? 30 : (t.length * 0.25).round();
  const classes = ['.!?;:', ',', ' '];
  for (final cls in classes) {
    var best = -1;
    final lo = target - win < 1 ? 1 : target - win;
    final hi = target + win > t.length - 1 ? t.length - 1 : target + win;
    for (var i = lo; i <= hi; i++) {
      if (!cls.contains(t[i])) continue;
      final pos = cls == ' ' ? i : i + 1;
      // الحد لازم يكون برا الأقواس، وقبل مسافة (مش بنص "3.5" أو "e.g.,x").
      if (depth[pos] != 0) continue;
      if (cls != ' ' && pos < t.length && t[pos] != ' ') continue;
      if (best < 0 || (pos - target).abs() < (best - target).abs()) best = pos;
    }
    if (best > 0 && best < t.length) return best;
  }
  // ما في ولا مسافة برا الأقواس قريبة: أقرب مسافة بأي مكان (ولا نقطع كلمة).
  var best = -1;
  for (var i = 1; i < t.length - 1; i++) {
    if (t[i] != ' ') continue;
    if (best < 0 || (i - target).abs() < (best - target).abs()) best = i;
  }
  return best > 0 ? best : (frac < 0.5 ? 0 : t.length);
}

/// قطعة ترجمة جزء من آية مقسومة: من [from] لـ [to] (نسبة موقع الجزء بالآية).
/// نص المصدر نفسه بدون تغيير أي حرف — بس مقطوع. null = اعرض الترجمة كاملة
/// (النطاق مش معروف، أو النص أقصر من إنه ينقسم). نص فاضي = جزء صغير كثير
/// (كلمة أو كلمتين) معناه داخل بقطعة الجزء اللي جنبه، فما بيظهر تحته شي
/// (أحسن من تكرار الترجمة كاملة تحته وتحت جيرانه).
String? translationPiece(String t, double? from, double? to, int partCount) {
  if (from == null || to == null || partCount <= 1) return null;
  if (from <= 0 && to >= 1) return null;
  if (t.length < 24 * partCount) return null;
  final a = translationBoundary(t, from), b = translationBoundary(t, to);
  if (a >= b) return '';
  return t.substring(a, b).trim();
}

/// نصوص الترجمات المحمّلة (بلا قاعدة بيانات ولا Flutter): لغة ← 6236 نصًّا
/// بترتيب المصحف. تُمرَّر لـ `AyahOverlayFrame` (المعاينة والتصدير نفس الشيء).
class OverlayTranslationTexts {
  final Map<String, List<String>> ayah;
  final Map<String, List<String>> tafsir;

  /// اسم التفسير المترجَم لكل لغة (مثلًا "Al-Mukhtasar…") لإظهاره بالمحرر.
  final Map<String, String> tafsirNames;

  /// أسماء السور بالحروف اللاتينية لكل لغة (رقم ← اسم).
  final Map<String, Map<int, String>> surahNames;

  const OverlayTranslationTexts({
    this.ayah = const {},
    this.tafsir = const {},
    this.tafsirNames = const {},
    this.surahNames = const {},
  });

  static const OverlayTranslationTexts empty = OverlayTranslationTexts();

  String? _get(List<String>? list, int s, int a) {
    final i = ayahIndex(s, a);
    if (list == null || i == null || i >= list.length) return null;
    final t = list[i];
    return t.trim().isEmpty ? null : t;
  }

  /// ترجمة معنى الآية (نص المصدر كما هو).
  String? ayahText(String lang, int s, int a) => _get(ayah[lang], s, a);

  /// ترجمة التفسير (نص المصدر كما هو).
  String? tafsirText(String lang, int s, int a) => _get(tafsir[lang], s, a);

  bool hasAyah(String lang) => ayah.containsKey(lang);
  bool hasTafsir(String lang) => tafsir.containsKey(lang);

  String? surahName(String lang, int s) => surahNames[lang]?[s];

  /// "Al-Baqarah • Verse 255".
  String? surahRefText(String lang, int s, int a) {
    final n = surahName(lang, s);
    final head = (n == null || n.trim().isEmpty) ? 'Surah $s' : n.trim();
    return '$head • ${kVerseWord[lang] ?? 'Verse'} $a';
  }
}
