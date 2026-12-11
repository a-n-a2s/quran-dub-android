// يوم 14: خيارات دقة التصدير (زر بجانب "تصدير"): حد الأصل، وسقف الخطة، والاختيار.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_dub/export/export_quality.dart';
import 'package:quran_dub/export/export_settings.dart';

QualityState stateOf(List<QualityOption> o, int r) => o.firstWhere((x) => x.shortSide == r).state;

void main() {
  test('القائمة من 144p إلى 4K', () {
    final o = qualityOptions(width: 2160, height: 3840);
    expect([for (final x in o) x.label], ['144p', '240p', '360p', '480p', '720p', '1080p', '2K', '4K']);
    expect(o.every((x) => x.enabled), isTrue);
  });

  test('الأعلى من دقة الأصل غير متاح', () {
    final o = qualityOptions(width: 1080, height: 1920);
    expect(stateOf(o, 1080), QualityState.available);
    expect(stateOf(o, 1440), QualityState.aboveSource);
    expect(stateOf(o, 2160), QualityState.aboveSource);
  });

  test(r'سقف الخطة: المجانية 720p، و1$ و1.5$ حتى 1080p، و3$ حتى 4K', () {
    expect(planMaxShortSide(PlanTier.free), 720);
    expect(planMaxShortSide(PlanTier.monthly1), 1080);
    expect(planMaxShortSide(PlanTier.monthly15), 1080);
    expect(planMaxShortSide(PlanTier.monthly3), 2160);
    final o = qualityOptions(width: 2160, height: 3840, planCap: 720);
    expect(stateOf(o, 720), QualityState.available);
    expect(stateOf(o, 1080), QualityState.abovePlan);
    expect(stateOf(o, 2160), QualityState.abovePlan);
    // فوق الأصل يغلب على فوق الخطة (لا فائدة من الترقية له).
    final small = qualityOptions(width: 720, height: 1280, planCap: 480);
    expect(stateOf(small, 720), QualityState.abovePlan);
    expect(stateOf(small, 1080), QualityState.aboveSource);
  });

  test('دقة أصل غير قياسية تظهر خيارًا باسمها', () {
    final o = qualityOptions(width: 1000, height: 1778);
    final orig = o.firstWhere((x) => x.isOriginal);
    expect(orig.shortSide, 1000);
    expect(orig.enabled, isTrue);
    expect(o.indexOf(orig), o.indexWhere((x) => x.shortSide == 1080) - 1);
    expect(stateOf(o, 1080), QualityState.aboveSource);
    expect(exportSizeFor(1000, 1778, quality: orig.quality), const ExportSize(1000, 1778));
  });

  test('الاختيار: الأعلى المتاح، أو آخر اختيار ضمن المتاح', () {
    final o = qualityOptions(width: 1080, height: 1920, planCap: 720);
    expect(pickQuality(o).shortSide, 720);
    expect(pickQuality(o, preferred: 480).shortSide, 480);
    expect(pickQuality(o, preferred: 2160).shortSide, 720);
    final all = qualityOptions(width: 1080, height: 1920);
    expect(pickQuality(all).shortSide, 1080);
    expect(pickQuality(all, preferred: 600).shortSide, 480);
  });

  test('أبعاد الناتج للخيار المختار', () {
    final q = qualityOptions(width: 1080, height: 1920).firstWhere((x) => x.shortSide == 480).quality;
    final s = exportSizeFor(1080, 1920, quality: q);
    expect(s.shortSide, 480);
    expect(s.width.isEven && s.height.isEven, isTrue);
    expect(s, const ExportSize(480, 854));
  });
}
