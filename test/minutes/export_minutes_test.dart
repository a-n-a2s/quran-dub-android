// يوم 13: عدّاد دقائق التصدير المحلي (مؤقت لحد يوم 16): يحسب التصدير الفعلي
// فقط، مرة واحدة لكل تصدير، ويبدأ من صفر كل شهر. عرض فقط.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_dub/minutes/export_minutes.dart';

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
}
