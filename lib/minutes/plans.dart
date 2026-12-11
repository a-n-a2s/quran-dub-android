// يوم 14 (طلب أنس): صفحة "النسخ التلقائي لآيات القرآن". الخطط من المواصفات
// القسم 7 (الجدول النهائي 2026-12-01). عرض فقط: لا كود دفع قبل يوم 17،
// وزر "اشترك" يعرض "قريبًا". العدّاد محلي مؤقت لحد يوم 16.
import '../l10n/strings.dart';

/// خطة مدفوعة: الاسم والسعر الشهري والسنوي والدقائق وأعلى جودة.
class PaidPlan {
  final String nameKey;
  final num monthly;
  final num yearly;
  final int minutes;
  final String quality;
  const PaidPlan(this.nameKey, this.monthly, this.yearly, this.minutes, this.quality);
}

const kPaidPlans = [
  PaidPlan('auto.plan1', 1, 10, 40, '1080p'),
  PaidPlan('auto.plan2', 1.5, 15, 70, '1080p'),
  PaidPlan('auto.plan3', 3, 30, 150, '4K'),
];

/// المجاني: 20 دقيقة بالشهر (15 بلا علامة مائية + 5 بشعار صغير)، حتى 720p.
const kFreeMinutes = 20;
const kFreeClean = 15;
const kFreeMarked = 5;
const kFreeQuality = '720p';

/// باقة الدقائق الإضافية: 15 دقيقة مقابل 0.5 دولار، لمرة واحدة.
const kTopupMinutes = 15;
const kTopupPrice = 0.5;

/// مدة مقروءة بوحداتها (دقيقة وثانية تحت الساعة، وساعة ودقيقة فوقها):
/// "٣ دقائق و١٠ ثوانٍ"، "ساعة واحدة و٢٠ دقيقة"،
/// "18 seconds". بالعربية تُراعى قاعدة العدد والمعدود (1، 2، 3–10، 11+).
/// صفر = "٠ دقيقة".
String formatDuration(AppStrings s, double seconds) {
  final total = seconds.isFinite && seconds > 0 ? seconds.round() : 0;
  final h = total ~/ 3600, m = (total % 3600) ~/ 60, sec = total % 60;
  String unit(String base, int n) {
    if (n == 1) return s.t('dur.${base}1');
    if (n == 2) return s.t('dur.${base}2');
    final r = n % 100;
    return s.t(r >= 3 && r <= 10 ? 'dur.${base}Few' : 'dur.${base}Many', {'n': n});
  }

  String join(String a, String b) => s.t('dur.join', {'a': a, 'b': b});
  if (h > 0) return m > 0 ? join(unit('h', h), unit('m', m)) : unit('h', h);
  if (m > 0) return sec > 0 ? join(unit('m', m), unit('s', sec)) : unit('m', m);
  if (sec > 0) return unit('s', sec);
  return unit('m', 0);
}
