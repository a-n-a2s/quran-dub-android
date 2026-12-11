// يوم 14 (طلب أنس 2026-12-11): اختيار دقة التصدير من زر بجانب "تصدير" في
// المحرر، كما في CapCut. قائمة من 144p إلى 4K:
// - الدقة الأعلى من دقة المقطع الأصلي غير متاحة (لا نكبّر الفيديو).
// - الدقة الأعلى من سقف الخطة مقفلة (المواصفات القسم 7: المجانية 720p، خطتا
//   1$ و1.5$ حتى 1080p، خطة 3$ حتى 4K). الدفع غير موجود بعد (يوم 17–18):
//   السقف يأتي من [EditorCapabilities.maxExportShortSide]، ويربطه يوم 18 بالخطة.
//
// جزء صافٍ بلا Flutter، مختبر في test/export/export_quality_test.dart.
import 'dart:math' as math;

import 'export_settings.dart';

/// الدقات المعروضة (أقصر ضلع بالبكسل)، من الأصغر للأكبر.
const List<int> kExportResolutions = [144, 240, 360, 480, 720, 1080, 1440, 2160];

/// خطط الاشتراك (المواصفات القسم 7). يوم 18 يقرأ الخطة الفعلية من Google Play.
enum PlanTier { free, monthly1, monthly15, monthly3 }

/// أعلى دقة تصدير للخطة (أقصر ضلع).
int planMaxShortSide(PlanTier t) => switch (t) {
      PlanTier.free => 720,
      PlanTier.monthly1 || PlanTier.monthly15 => 1080,
      PlanTier.monthly3 => 2160,
    };

/// اسم الدقة كما يعرضه المحرر: 720p، 1080p، 2K، 4K.
String resolutionLabel(int shortSide) {
  if (shortSide >= 2160) return '4K';
  if (shortSide >= 1440) return '2K';
  return '${shortSide}p';
}

enum QualityState {
  available,

  /// أعلى من دقة المقطع الأصلي.
  aboveSource,

  /// أعلى من سقف الخطة.
  abovePlan,
}

class QualityOption {
  /// أقصر ضلع للناتج. [isOriginal] = دقة المقطع الأصلي نفسها (غير قياسية).
  final int shortSide;
  final bool isOriginal;
  final QualityState state;
  const QualityOption(this.shortSide, this.state, {this.isOriginal = false});

  bool get enabled => state == QualityState.available;

  /// سقف التصدير لهذا الخيار.
  ExportQuality get quality => ExportQuality(maxShortSide: shortSide);

  String get label => resolutionLabel(shortSide);

  @override
  String toString() => '$label${isOriginal ? '*' : ''}:${state.name}';
}

/// خيارات الدقة لمقطع أبعاده (بعد الدوران) [width]×[height]، وسقف الخطة
/// [planCap] (null = بلا سقف). إن لم تكن دقة الأصل قياسية تُضاف كخيار "الأصل".
List<QualityOption> qualityOptions({required int width, required int height, int? planCap}) {
  final src = math.min(width, height);
  QualityState stateOf(int r) => r > src
      ? QualityState.aboveSource
      : (planCap != null && r > planCap ? QualityState.abovePlan : QualityState.available);
  final out = [for (final r in kExportResolutions) QualityOption(r, stateOf(r))];
  if (src > 0 && !kExportResolutions.contains(src)) {
    final i = out.indexWhere((o) => o.shortSide > src);
    out.insert(i < 0 ? out.length : i, QualityOption(src, stateOf(src), isOriginal: true));
  }
  return out;
}

/// الخيار المختار: أعلى خيار متاح لا يتجاوز [preferred] (آخر اختيار للمستخدم)؛
/// بلا تفضيل = أعلى خيار متاح (كما كان التصدير: بدقة الأصل).
QualityOption pickQuality(List<QualityOption> options, {int? preferred}) {
  final ok = [for (final o in options) if (o.enabled) o];
  if (ok.isEmpty) return options.first;
  if (preferred != null) {
    final fit = [for (final o in ok) if (o.shortSide <= preferred) o];
    if (fit.isNotEmpty) return fit.last;
    return ok.first;
  }
  return ok.last;
}
