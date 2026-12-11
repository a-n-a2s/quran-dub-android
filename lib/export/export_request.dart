// تجهيز خطة التصدير من المشروع (يوم 8). الجزء الصافي ([planForRequest])
// مختبر بـ test/export؛ رسم الصور نفسه بـ [OverlayRenderController].
import '../editor/media_tracks.dart';
import '../overlay/overlay_metrics.dart';
import '../overlay/overlay_style.dart';
import '../overlay/overlay_timeline.dart';
import '../overlay/overlay_translation.dart';
import '../pipeline/project_input.dart';
import '../pipeline/recitation_segment.dart';
import 'export_plan.dart';
import 'export_settings.dart';
import 'video_tools.dart';

/// شو بدنا نصدّر: المقطع، المقاطع (بعد التصحيح لاحقاً يوم 10)، وشكل النص
/// اللي اختاره المستخدم بالمعاينة.
class ExportRequest {
  final ProjectInput input;
  final List<RecitationSegment> segments;
  final OverlayStyle style;
  final ExportQuality quality;

  /// أسماء السور (رقم → اسم) لعنصر "اسم السورة ورقم الآية" (من جدول `surahs`).
  /// بدونها بيطلع "سورة 50".
  final Map<int, String>? surahNames;

  /// للتجربة بالـ CI: الـ Kotlin ما بيمسح صور النص والملف المؤقت.
  final bool keepWorkFiles;

  /// أدوات الفيديو (يوم 11): القص والصوت والتغميق. null = الافتراضي للمشروع.
  final VideoTools? tools;

  /// نصوص الترجمات المحمّلة (يوم 12): نفس اللي بالمعاينة.
  final OverlayTranslationTexts? translations;

  const ExportRequest({
    required this.input,
    required this.segments,
    this.style = const OverlayStyle(),
    this.quality = ExportQuality.original,
    this.surahNames,
    this.keepWorkFiles = false,
    this.tools,
    this.translations,
  });

  VideoTools get effectiveTools {
    final d = input.videoInfo.durationSeconds;
    final t = tools ?? VideoTools.defaultsFor(input);
    return input.videoInfo.durationMs > 0 ? t.normalized(d) : t;
  }

  /// بداية ونهاية القص (ثواني من أول الأصل). بدون مدة معروفة: بدون قص.
  (double, double) get trimWindow {
    final info = input.videoInfo;
    if (info.durationMs <= 0) return (0, double.infinity);
    final t = effectiveTools;
    return (t.startFor(info.durationSeconds), t.endFor(info.durationSeconds));
  }

  /// المقاطع على خط الناتج (بعد القص، بنفس الطول والترتيب).
  List<RecitationSegment> get outputSegments {
    final (s, e) = trimWindow;
    return trimSegments(segments, s, e);
  }

  /// مدة الناتج (بعد القص)، أو null لو مش معروفة.
  double? get outputDuration {
    final info = input.videoInfo;
    if (info.durationMs <= 0) return null;
    final (s, e) = trimWindow;
    return e - s;
  }

  ExportSize get size => exportSizeFor(
      input.videoInfo.rotatedWidth, input.videoInfo.rotatedHeight,
      quality: quality);

  /// نفس الخط الزمني تبع المعاينة بالضبط (نفس الدالة ونفس المدة).
  /// يوم 11: على خط الناتج بعد القص (المقاطع منزاحة بـ −بداية القص).
  OverlayTimeline get timeline =>
      OverlayTimeline.build(outputSegments, videoDuration: outputDuration);
}

/// مسار صورة المقطع رقم [i] بمجلد العمل.
String overlayPngPath(String workDir, int i) =>
    '$workDir/overlays/cue_${i.toString().padLeft(4, '0')}.png';

/// يوم 13: أجزاء مسار صوت على خط الناتج، أو null لو تغطي الناتج كله.
List<TimeRange>? outputKeepFor(
    VideoTools tools, MediaTrack track, double duration, double trimStart, double trimEnd) {
  if (duration <= 0 || !trimEnd.isFinite) return null;
  final out = piecesOnOutput(tools.piecesOf(track, duration), trimStart, trimEnd);
  return coversRange(out, 0, trimEnd - trimStart) ? null : out;
}

/// الخطة كاملة (بدون رسم): الأبعاد، الـ bitrate، الشريط، المقاطع، الصوت...
ExportPlan planForRequest(
  ExportRequest req, {
  required String id,
  required String workDir,
  required DateTime now,
}) {
  final size = req.size;
  final info = req.input.videoInfo;
  final metrics = OverlayMetrics.forSize(size.width, size.height);
  final tl = req.timeline;
  final fps = effectiveFps(info.fps);
  var tools = req.effectiveTools;
  final (trimStart, trimEnd) = req.trimWindow;
  final outSegs = req.outputSegments;
  final dur = info.durationSeconds;
  final vKeep = outputKeepFor(tools, MediaTrack.originalAudio, dur, trimStart, trimEnd);
  final eKeep = outputKeepFor(tools, MediaTrack.recitation, dur, trimStart, trimEnd);
  // مسار حُذفت كل أجزائه = مكتوم.
  if (vKeep != null && vKeep.isEmpty) tools = tools.copyWith(originalMuted: true);
  if (eKeep != null && eKeep.isEmpty) tools = tools.copyWith(recitationVolume: 0);
  final audio = ExportAudio.forInput(req.input, tools);
  return ExportPlan(
    id: id,
    inputPath: req.input.videoPath,
    audio: audio,
    videoKeep: audio.videoGain > 0 ? vKeep : null,
    externalKeep: audio.externalGain > 0 ? eKeep : null,
    externalOffsetSeconds: audio.externalGain > 0 ? tools.recitationOffset : 0,
    trimStartSeconds: trimStart,
    trimEndSeconds: trimEnd.isFinite && trimEnd < info.durationSeconds - 0.005 ? trimEnd : null,
    darken: tools.darken,
    size: size,
    sourceSize: ExportSize(info.rotatedWidth, info.rotatedHeight),
    videoBitrate: videoBitrateFor(size, fps),
    fps: fps,
    durationSeconds: req.outputDuration ?? info.durationSeconds,
    fileName: exportFileName(outSegs, now),
    outputPath: '$workDir/output.mp4',
    band: overlayBandForLayouts(metrics, req.style.allLayouts),
    cues: exportCuesFor(tl, (i) => overlayPngPath(workDir, i)),
    title: exportTitle(outSegs),
    style: req.style.toJson(),
  );
}
