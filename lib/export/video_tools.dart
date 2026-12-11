// أدوات الفيديو (يوم 11، المواصفات القسم 5 والقسم 2): قص البداية والنهاية، صوت
// المقطع الأصلي (سلايدر + كتم)، دمج ملف التلاوة المنفصل مع صوت الفيديو بنسبة،
// وتغميق خفيف للفيديو تحت النص.
//
// **مكان واحد للإعدادات**: [VideoTools] بينحفظ مع تعديلات المشروع
// (`ProjectEditStore`)، والمعاينة بالمحرر والتصدير (`ExportRequest` → `plan.json`)
// بيقروا من نفس القيم. جزء صافي بدون Flutter، مختبر بـ test/export.
import 'dart:math' as math;

import '../editor/media_tracks.dart';
import '../pipeline/project_input.dart';
import '../pipeline/recitation_segment.dart';

/// أقل مدة للمقطع بعد القص (ثواني).
const double kMinTrimmedDuration = 1.0;

/// أقصى تغميق (ما بنخلّي الفيديو يسوّد).
const double kMaxDarken = 0.6;

class VideoTools {
  /// بداية القص (ثواني من أول المقطع الأصلي).
  final double trimStart;

  /// نهاية القص (ثواني من أول المقطع الأصلي). null = لآخر المقطع.
  final double? trimEnd;

  /// صوت المقطع الأصلي 0..1.
  final double originalVolume;

  /// كتم صوت المقطع الأصلي (بيحفظ قيمة السلايدر).
  final bool originalMuted;

  /// صوت ملف التلاوة المنفصل 0..1 (لما يكون مفعّل).
  final double recitationVolume;

  /// تغميق الفيديو تحت النص 0..[kMaxDarken] (0 = بدون).
  final double darken;

  /// يوم 13: أجزاء صوت المقطع الأصلي المحفوظة (على خط الفيديو الأصلي، انظر
  /// `media_tracks.dart`). null = الصوت كله (المشاريع القديمة كذلك).
  final List<TimeRange>? originalKeep;

  /// يوم 13: أجزاء صوت ملف التلاوة المنفصل المحفوظة. null = كله.
  final List<TimeRange>? recitationKeep;

  const VideoTools({
    this.trimStart = 0,
    this.trimEnd,
    this.originalVolume = 1,
    this.originalMuted = false,
    this.recitationVolume = 1,
    this.darken = 0,
    this.originalKeep,
    this.recitationKeep,
  });

  /// أجزاء المسار [track] على مقطع مدته [duration] (الافتراضي: كله).
  List<TimeRange> piecesOf(MediaTrack track, double duration) => normalizePieces(
      switch (track) {
        MediaTrack.originalAudio => originalKeep,
        MediaTrack.recitation => recitationKeep,
        MediaTrack.video => [(startFor(duration), endFor(duration))],
      },
      duration);

  /// الافتراضي حسب المشروع: لو في ملف تلاوة منفصل مفعّل، صوت الفيديو مكتوم
  /// (نفس سلوك الأيام 7–10: التلاوة بتستبدله)، والمستخدم بيرفعه للدمج.
  factory VideoTools.defaultsFor(ProjectInput input) =>
      VideoTools(originalMuted: input.useExternalAudio && input.externalAudioPath != null);

  /// الكسب الفعلي لصوت الفيديو (0 لو مكتوم).
  double get originalGain => originalMuted ? 0 : originalVolume.clamp(0.0, 1.0).toDouble();

  double get recitationGain => recitationVolume.clamp(0.0, 1.0).toDouble();

  /// نهاية القص الفعلية لمقطع مدته [duration].
  double endFor(double duration) {
    final e = trimEnd;
    if (e == null || e >= duration) return duration;
    return math.max(e, math.min(duration, trimStart + kMinTrimmedDuration));
  }

  double startFor(double duration) =>
      trimStart.clamp(0.0, math.max(0.0, duration - kMinTrimmedDuration)).toDouble();

  /// مدة الناتج بعد القص.
  double trimmedDuration(double duration) =>
      duration <= 0 ? 0 : math.max(0.0, endFor(duration) - startFor(duration));

  bool isTrimmed(double duration) =>
      duration > 0 && (startFor(duration) > 0.005 || endFor(duration) < duration - 0.005);

  bool get isDefault =>
      trimStart == 0 &&
      trimEnd == null &&
      originalVolume == 1 &&
      !originalMuted &&
      recitationVolume == 1 &&
      darken == 0 &&
      originalKeep == null &&
      recitationKeep == null;

  /// نسخة مضبوطة على مدة المقطع: البداية ≥ 0، النهاية ≤ المدة، والفرق ≥
  /// [kMinTrimmedDuration]. النهاية بآخر المقطع = null.
  VideoTools normalized(double duration) {
    if (duration <= 0) return this;
    final s = startFor(duration);
    var e = endFor(duration);
    if (e - s < kMinTrimmedDuration) e = math.min(duration, s + kMinTrimmedDuration);
    return VideoTools(
      trimStart: _r(s),
      trimEnd: e >= duration - 0.005 ? null : _r(e),
      originalVolume: originalVolume.clamp(0.0, 1.0).toDouble(),
      originalMuted: originalMuted,
      recitationVolume: recitationVolume.clamp(0.0, 1.0).toDouble(),
      darken: darken.clamp(0.0, kMaxDarken).toDouble(),
      originalKeep: _normKeep(originalKeep, duration),
      recitationKeep: _normKeep(recitationKeep, duration),
    );
  }

  /// أجزاء تغطي المقطع كله = null (الافتراضي).
  static List<TimeRange>? _normKeep(List<TimeRange>? k, double duration) {
    if (k == null) return null;
    final n = normalizePieces(k, duration);
    return n.length == 1 && coversRange(n, 0, duration) ? null : n;
  }

  VideoTools copyWith({
    double? trimStart,
    double? trimEnd,
    bool clearTrimEnd = false,
    double? originalVolume,
    bool? originalMuted,
    double? recitationVolume,
    double? darken,
    List<TimeRange>? originalKeep,
    bool clearOriginalKeep = false,
    List<TimeRange>? recitationKeep,
    bool clearRecitationKeep = false,
  }) =>
      VideoTools(
        trimStart: trimStart ?? this.trimStart,
        trimEnd: clearTrimEnd ? null : (trimEnd ?? this.trimEnd),
        originalVolume: originalVolume ?? this.originalVolume,
        originalMuted: originalMuted ?? this.originalMuted,
        recitationVolume: recitationVolume ?? this.recitationVolume,
        darken: darken ?? this.darken,
        originalKeep: clearOriginalKeep ? null : (originalKeep ?? this.originalKeep),
        recitationKeep: clearRecitationKeep ? null : (recitationKeep ?? this.recitationKeep),
      );

  Map<String, Object?> toJson() => {
        'trimStart': _r(trimStart),
        if (trimEnd != null) 'trimEnd': _r(trimEnd!),
        'originalVolume': _r(originalVolume),
        'originalMuted': originalMuted,
        'recitationVolume': _r(recitationVolume),
        'darken': _r(darken),
        if (originalKeep != null) 'originalKeep': piecesToJson(originalKeep!),
        if (recitationKeep != null) 'recitationKeep': piecesToJson(recitationKeep!),
      };

  static VideoTools fromJson(Object? j, {VideoTools fallback = const VideoTools()}) {
    if (j is! Map) return fallback;
    double? d(Object? v) => v is num ? v.toDouble() : null;
    return VideoTools(
      trimStart: math.max(0, d(j['trimStart']) ?? 0),
      trimEnd: d(j['trimEnd']),
      originalVolume: (d(j['originalVolume']) ?? 1).clamp(0.0, 1.0).toDouble(),
      originalMuted: j['originalMuted'] == true,
      recitationVolume: (d(j['recitationVolume']) ?? 1).clamp(0.0, 1.0).toDouble(),
      darken: (d(j['darken']) ?? 0).clamp(0.0, kMaxDarken).toDouble(),
      originalKeep: piecesFromJson(j['originalKeep']),
      recitationKeep: piecesFromJson(j['recitationKeep']),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is VideoTools &&
      other.trimStart == trimStart &&
      other.trimEnd == trimEnd &&
      other.originalVolume == originalVolume &&
      other.originalMuted == originalMuted &&
      other.recitationVolume == recitationVolume &&
      other.darken == darken &&
      samePieces(other.originalKeep, originalKeep) &&
      samePieces(other.recitationKeep, recitationKeep);

  @override
  int get hashCode =>
      Object.hash(trimStart, trimEnd, originalVolume, originalMuted, recitationVolume, darken,
          originalKeep?.length, recitationKeep?.length);
}

double _r(double v) => (v * 1000).round() / 1000;

/// المقاطع على خط الناتج بعد القص [start]..[end] (ثواني من أول الأصل). **القص
/// مش حذف**: القائمة بنفس الطول والترتيب (فمفاتيح `segmentScales` و
/// `segmentStyles` = مكان المقطع بالقائمة بتضل صح)، وكل مقطع بينزاح بـ
/// −[start]. المقطع اللي برا القص كله بيصير مخفي بطول صفر عند الحد (ما بيطلع
/// بالتصدير)، واللي بيقطعه الحد بينقص عنده. بتشتغل على المقاطع المعدّلة نفسها
/// (اللي من `ProjectEditStore`).
List<RecitationSegment> trimSegments(List<RecitationSegment> segments, double start, double end) {
  if (start <= 0 && end.isInfinite) return segments;
  final d = end - start;
  return [
    for (final s in segments)
      if (s.end <= start)
        s.copyWith(start: 0, end: 0, kind: SegmentKind.istiadha)
      else if (s.start >= end)
        s.copyWith(start: d, end: d, kind: SegmentKind.istiadha)
      else
        s.copyWith(
          start: math.max(0.0, s.start - start),
          end: math.min(d, s.end - start),
          holdUntil: s.holdUntil == null ? null : s.holdUntil! - start,
        ),
  ];
}

/// سحب مقبض القص: بيرجّع (بداية، نهاية) جديدة. المقبض ما بيتخطى التاني، وبيضل
/// بينهم [kMinTrimmedDuration] على الأقل، وجوا [0, duration].
(double, double) dragTrimHandle(
    {required double start, required double end, required double duration, required bool isStart, required double to}) {
  final minLen = math.min(kMinTrimmedDuration, duration);
  if (isStart) {
    return (to.clamp(0.0, math.max(0.0, end - minLen)).toDouble(), end);
  }
  return (start, to.clamp(math.min(duration, start + minLen), duration).toDouble());
}
