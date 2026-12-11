/// نوع المقطع بقائمة خط الأنابيب (يوم 5).
enum SegmentKind {
  /// آية كاملة بجزء واحد.
  fullAyah,

  /// جزء من آية (الآية انقسمت على وقفات القارئ، أو المقطع بلّش/خلص بنصها).
  partialAyah,

  /// بسملة انقرأت قبل سورة (بنفس ستايل الآية، بدون تفسير). بسملة الفاتحة
  /// هي الآية 1:1 فبتطلع [fullAyah] مع تفسيرها.
  basmala,

  /// استعاذة: ما بتنكتب أبداً (المواصفات، القسم 3).
  istiadha,

  /// مش قرآن (مقدمة، دعاء، أو مقطع ما انطابق): مكان لنص المستخدم، والشاشة
  /// فاضية فيه افتراضياً.
  nonQuran,
}

/// طريقة عرض التفسير لما الآية تنقسم على أكثر من جزء.
enum TafsirMode {
  /// (الافتراضي، حسب المواصفات القسم 3) كل جزء بياخد قطعة من التفسير،
  /// مقسومة على حدود الجمل/الفواصل بنسبة طول الجزء.
  split,

  /// زي المقطع المرجعي تبع أنس: التفسير كامل تحت كل جزء.
  fullUnderEachPart,
}

class RecitationSegment {
  /// بالثواني من بداية الملف (وقت الكلام نفسه).
  final double start;
  final double end;
  final SegmentKind kind;

  /// للآيات والبسملة (البسملة: null).
  final int? surah;
  final int? ayah;

  /// رقم الجزء (من 1) من [partCount] لنفس الآية بهالتلاوة.
  final int part;
  final int partCount;

  /// النص العثماني للعرض: الآية كاملة أو الجزء مقطوع على حدود الكلمات.
  /// فاضي للاستعاذة وللأجزاء غير القرآنية.
  final String text;

  /// رقم الآية بيطلع مع آخر جزء بس (ولما الجزء بيوصل لآخر الآية).
  final bool showAyahNumber;

  /// التفسير المعروض تحت هالجزء (حسب [TafsirMode]).
  final String tafsir;

  /// تفسير الآية كامل (لخيار "تفسير كامل تحت كل جزء" وللمحرر).
  final String tafsirFull;

  /// قطعة التفسير الخاصة بهالجزء بنمط [TafsirMode.split] دايماً (بغض النظر
  /// عن [tafsir]): الآية اللي ما انقسمت أو تفسيرها قصير = نفس [tafsirFull].
  /// بيخلّي المعاينة تبدّل بين النمطين بدون إعادة التحليل (يوم 7). فاضي
  /// للبسملة/الاستعاذة/غير القرآني.
  final String tafsirSplit;

  final double confidence;

  /// ثقة واطية أو موقع مش محسوم → بده مراجعة (التصحيح اليدوي، القسم 4).
  final bool needsReview;

  /// للأجزاء غير القرآنية: لو التطبيق شكّ إنها آية بثقة واطية، اقتراحه
  /// ("سورة:آية") للمحرر.
  final String? suggestedRef;

  /// نص المستخدم للأجزاء غير القرآنية (null = الشاشة فاضية).
  final String? userText;

  /// نص التعرف الخام للمقطع (للتطوير والمراجعة).
  final String asrText;

  /// آية التعرف ما طلّعها بس أكيد انقرأت: بين آيتين انطابقوا بنفس السورة
  /// وبوقت كافي بينهم (مثلاً فاتحة العفاسي: 1:3 ← … ← 1:5). توقيتها مقدّر
  /// بنسبة طولها، ودايماً "بده مراجعة".
  final bool inferred;

  /// موقع الجزء بالآية كنسبة (0..1) من بدايتها لنهايتها، بمفتاح الآية (حروف
  /// بدون تشكيل). بيستعمله تقسيم الترجمة مع أجزاء الآية (طلب أنس 2026-11-29).
  /// null = مش معروف (مشاريع قديمة قبل الحقل) → الترجمة كاملة.
  final double? spanFrom;
  final double? spanTo;

  /// (يوم 13، بلاغ أنس: حذف آية من الخط الزمني كان يُبقي نصًّا ظاهرًا مكانها)
  /// أقصى وقت (ثوانٍ) يبقى فيه نص هذا المقطع ظاهرًا بعد نهايته. يُضبط عند حذف
  /// المقطع الذي بعده: كان النص يمتد "حتى بداية المقطع التالي" فيغطي وقت
  /// المحذوف. العرض الفعلي ينتهي عند min(بداية التالي، max(النهاية، هذا الحد)).
  /// null = بلا حد (السلوك الأصلي).
  final double? holdUntil;

  const RecitationSegment({
    required this.start,
    required this.end,
    required this.kind,
    this.surah,
    this.ayah,
    this.part = 1,
    this.partCount = 1,
    this.text = '',
    this.showAyahNumber = false,
    this.tafsir = '',
    this.tafsirFull = '',
    this.tafsirSplit = '',
    required this.confidence,
    this.needsReview = false,
    this.suggestedRef,
    this.userText,
    this.asrText = '',
    this.inferred = false,
    this.spanFrom,
    this.spanTo,
    this.holdUntil,
  });

  String? get ref => surah == null ? null : '$surah:$ayah';
  bool get isAyah =>
      kind == SegmentKind.fullAyah || kind == SegmentKind.partialAyah;

  /// بيطلع إشي على الشاشة؟
  bool get isVisible => switch (kind) {
        SegmentKind.istiadha => false,
        SegmentKind.nonQuran => (userText ?? '').isNotEmpty,
        _ => true,
      };

  /// (يوم 10، المحرر 2): زوّدنا الحقول اللي ممكن المحرر يعدّلها (التوقيت،
  /// "بده مراجعة"...) بدون ما نكسر استخدامات `copyWith(userText: ...)` و
  /// `copyWith(tafsir: ...)` الموجودة من قبل.
  RecitationSegment copyWith({
    double? start,
    double? end,
    SegmentKind? kind,
    int? surah,
    int? ayah,
    int? part,
    int? partCount,
    String? text,
    bool? showAyahNumber,
    String? tafsir,
    String? tafsirFull,
    String? tafsirSplit,
    double? confidence,
    bool? needsReview,
    String? suggestedRef,
    bool clearSuggestedRef = false,
    String? userText,
    bool clearUserText = false,
    String? asrText,
    bool? inferred,
    double? spanFrom,
    double? spanTo,
    double? holdUntil,
    bool clearHoldUntil = false,
  }) =>
      RecitationSegment(
        start: start ?? this.start,
        end: end ?? this.end,
        kind: kind ?? this.kind,
        surah: surah ?? this.surah,
        ayah: ayah ?? this.ayah,
        part: part ?? this.part,
        partCount: partCount ?? this.partCount,
        text: text ?? this.text,
        showAyahNumber: showAyahNumber ?? this.showAyahNumber,
        tafsir: tafsir ?? this.tafsir,
        tafsirFull: tafsirFull ?? this.tafsirFull,
        tafsirSplit: tafsirSplit ?? this.tafsirSplit,
        confidence: confidence ?? this.confidence,
        needsReview: needsReview ?? this.needsReview,
        suggestedRef: clearSuggestedRef ? null : (suggestedRef ?? this.suggestedRef),
        userText: clearUserText ? null : (userText ?? this.userText),
        asrText: asrText ?? this.asrText,
        inferred: inferred ?? this.inferred,
        spanFrom: spanFrom ?? this.spanFrom,
        spanTo: spanTo ?? this.spanTo,
        holdUntil: clearHoldUntil ? null : (holdUntil ?? this.holdUntil),
      );

  String get kindLabel => switch (kind) {
        SegmentKind.fullAyah => 'آية',
        SegmentKind.partialAyah => 'جزء $part/$partCount',
        SegmentKind.basmala => 'بسملة',
        SegmentKind.istiadha => 'استعاذة (مخفية)',
        SegmentKind.nonQuran => (userText ?? '').trim().isEmpty
            ? 'ليس قرآنًا (فارغ)'
            : 'نص المستخدم',
      };

  /// سطر ملخص: [0.10–5.51s] 1:1 آية ثقة 90%
  String describe() {
    final where = ref ?? '';
    final review = needsReview ? ' ⚠️ بحاجة إلى مراجعة' : '';
    final sug = (suggestedRef == null ? '' : ' (اقتراح $suggestedRef)') +
        (inferred ? ' (مستنتجة: لم يلتقطها التعرّف)' : '');
    return '[${start.toStringAsFixed(2)}–${end.toStringAsFixed(2)}s] '
        '${where.isEmpty ? '' : '$where '}$kindLabel'
        '${showAyahNumber ? ' ﴿$ayah﴾' : ''} ثقة ${(confidence * 100).round()}%'
        '$sug$review';
  }

  Map<String, Object?> toJson() => {
        'start': start,
        'end': end,
        'kind': kind.name,
        'surah': surah,
        'ayah': ayah,
        'part': part,
        'part_count': partCount,
        'text': text,
        'show_ayah_number': showAyahNumber,
        'tafsir': tafsir,
        'tafsir_full': tafsirFull,
        'tafsir_split': tafsirSplit,
        'confidence': double.parse(confidence.toStringAsFixed(3)),
        'needs_review': needsReview,
        'suggested_ref': suggestedRef,
        'user_text': userText,
        'asr_text': asrText,
        'inferred': inferred,
        if (spanFrom != null) 'span_from': spanFrom,
        if (spanTo != null) 'span_to': spanTo,
        if (holdUntil != null) 'hold_until': holdUntil,
      };

  /// من [toJson] (يوم 10: تخزين تعديلات المحرر محلياً، `ProjectEditStore`).
  /// حقل ناقص أو بنوع غلط بياخد الافتراضي، فملف تالف جزئياً ما بيوقّع
  /// التطبيق (نفس مبدأ `OverlayTemplate.fromJson`).
  static RecitationSegment? fromJson(Object? j) {
    if (j is! Map) return null;
    final start = j['start'], end = j['end'];
    if (start is! num || end is! num) return null;
    SegmentKind kind = SegmentKind.nonQuran;
    for (final k in SegmentKind.values) {
      if (k.name == j['kind']) kind = k;
    }
    int? asInt(Object? v) => v is num ? v.toInt() : null;
    String asStr(Object? v, [String fallback = '']) => v is String ? v : fallback;
    return RecitationSegment(
      start: start.toDouble(),
      end: end.toDouble(),
      kind: kind,
      surah: asInt(j['surah']),
      ayah: asInt(j['ayah']),
      part: asInt(j['part']) ?? 1,
      partCount: asInt(j['part_count']) ?? 1,
      text: asStr(j['text']),
      showAyahNumber: j['show_ayah_number'] == true,
      tafsir: asStr(j['tafsir']),
      tafsirFull: asStr(j['tafsir_full']),
      tafsirSplit: asStr(j['tafsir_split']),
      confidence: (j['confidence'] is num) ? (j['confidence'] as num).toDouble() : 0,
      needsReview: j['needs_review'] == true,
      suggestedRef: j['suggested_ref'] is String ? j['suggested_ref'] as String : null,
      userText: j['user_text'] is String ? j['user_text'] as String : null,
      asrText: asStr(j['asr_text']),
      inferred: j['inferred'] == true,
      spanFrom: (j['span_from'] is num) ? (j['span_from'] as num).toDouble() : null,
      spanTo: (j['span_to'] is num) ? (j['span_to'] as num).toDouble() : null,
      holdUntil: (j['hold_until'] is num) ? (j['hold_until'] as num).toDouble() : null,
    );
  }
}
