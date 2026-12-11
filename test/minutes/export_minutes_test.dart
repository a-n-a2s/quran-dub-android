// يوم 13: عدّاد دقائق التصدير المحلي (مؤقت لحد يوم 16): يحسب التصدير الفعلي
// فقط، مرة واحدة لكل تصدير، ويبدأ من صفر كل شهر. عرض فقط.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_dub/l10n/strings.dart';
import 'package:quran_dub/minutes/export_minutes.dart';
import 'package:quran_dub/minutes/plans.dart';

void main() {
  test('الجمع، وعدم الحساب مرتين، وبداية شهر جديد', () {
    var m = ExportMinutes('2026-12', 0, const []);
    m = m.add('a', 90, DateTime(2026, 12, 11));
    m = m.add('a', 90, DateTime(2026, 12, 11)); // التصدير نفسه
    m = m.add('b', 30, DateTime(2026, 12, 12));
    expect(m.minutes, closeTo(2.0, 1e-9));
    expect(m.at(DateTime(2027, 1, 2)).minutes, 0);
    final jan = m.add('c', 60, DateTime(2027, 1, 2));
    expect(jan.month, '2027-01');
    expect(jan.minutes, closeTo(1, 1e-9));
  });

  test('الحفظ والتحميل، والملف التالف = صفر', () async {
    final dir = Directory.systemTemp.createTempSync('ayah_min');
    addTearDown(() => dir.deleteSync(recursive: true));
    final f = File('${dir.path}/m.json');
    final now = DateTime(2026, 12, 11);
    final st = ExportMinutesStore(f, clock: () => now);
    await st.record('x', 120);
    final again = ExportMinutesStore(f, clock: () => now);
    await again.load();
    expect(again.value.value.minutes, closeTo(2, 1e-9));
    f.writeAsStringSync('{bad');
    final broken = ExportMinutesStore(f, clock: () => now);
    await broken.load();
    expect(broken.value.value.minutes, 0);
  });

  test('يوم 14: المدة بوحداتها بدل "0.3" (العدد والمعدود بالعربية)', () {
    const ar = AppStrings(AppLang.ar), en = AppStrings(AppLang.en), ms = AppStrings(AppLang.ms);
    expect(formatDuration(ar, 0), '٠ دقيقة');
    expect(formatDuration(ar, 18), '١٨ ثانية');
    expect(formatDuration(ar, 1), 'ثانية واحدة');
    expect(formatDuration(ar, 2), 'ثانيتان');
    expect(formatDuration(ar, 7), '٧ ثوانٍ');
    expect(formatDuration(ar, 60), 'دقيقة واحدة');
    expect(formatDuration(ar, 130), 'دقيقتان و١٠ ثوانٍ');
    expect(formatDuration(ar, 3 * 60 + 2), '٣ دقائق وثانيتان');
    expect(formatDuration(ar, 20 * 60), '٢٠ دقيقة');
    expect(formatDuration(ar, 12 * 60 + 40), '١٢ دقيقة و٤٠ ثانية');
    expect(formatDuration(ar, 16 * 60 + 58), '١٦ دقيقة و٥٨ ثانية');
    expect(formatDuration(ar, 3600 + 20 * 60), 'ساعة واحدة و٢٠ دقيقة');
    expect(formatDuration(ar, 2 * 3600), 'ساعتان');
    expect(formatDuration(ar, 5 * 3600 + 60), '٥ ساعات ودقيقة واحدة');
    expect(formatDuration(en, 18), '18 seconds');
    expect(formatDuration(en, 3 * 60 + 10), '3 minutes 10 seconds');
    expect(formatDuration(en, 20 * 60), '20 minutes');
    expect(formatDuration(ms, 3600 + 60), '1 jam 1 minit');
    expect(ar.t('minutes.chip', {'u': formatDuration(ar, 18), 't': formatDuration(ar, kFreeMinutes * 60)}),
        'دقائق التصدير: ١٨ ثانية من ٢٠ دقيقة');
  });

  test('يوم 14: الخطط كما بالمواصفات القسم 7', () {
    expect([for (final p in kPaidPlans) p.monthly], [1, 1.5, 3]);
    expect([for (final p in kPaidPlans) p.yearly], [10, 15, 30]);
    expect([for (final p in kPaidPlans) p.minutes], [40, 70, 150]);
    expect([for (final p in kPaidPlans) p.quality], ['1080p', '1080p', '4K']);
    expect(kFreeMinutes, kFreeClean + kFreeMarked);
    expect(kFreeQuality, '720p');
    expect((kTopupMinutes, kTopupPrice), (15, 0.5));
    for (final l in AppLang.values) {
      final s = AppStrings(l);
      for (final p in kPaidPlans) {
        expect(s.t(p.nameKey), isNot(p.nameKey));
      }
      for (final b in ['h', 'm', 's']) {
        for (final f in ['1', '2', 'Few', 'Many']) {
          expect(s.t('dur.$b$f'), isNot('dur.$b$f'));
        }
      }
    }
  });
}
