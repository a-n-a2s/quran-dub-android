// خطة الختمة ونموذجها وتخزينها: أجزاء صافية بلا واجهة.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_dub/khatma/khatma.dart';
import 'package:quran_dub/khatma/khatma_plan.dart';
import 'package:quran_dub/mushaf/mushaf_data.dart';

void _valid(KhatmaPlan p, int days) {
  expect(p.days, days);
  expect(p.ends.last, kMushafPages);
  var prev = 0;
  var total = 0;
  for (var d = 1; d <= p.days; d++) {
    expect(p.endOf(d), greaterThan(prev));
    expect(p.startOf(d), prev + 1);
    total += p.pagesOf(d);
    prev = p.endOf(d);
  }
  expect(total, kMushafPages);
}

void main() {
  group('KhatmaPlan', () {
    test('even: ثلاثون يومًا تغطي ٦٠٤ صفحة بلا فجوات', () {
      for (final n in [1, 2, 7, 10, 30, 60, 99, 604]) {
        _valid(KhatmaPlan.even(n), n);
      }
      final p = KhatmaPlan.even(30);
      for (var d = 1; d <= 30; d++) {
        expect(p.pagesOf(d), inInclusiveRange(20, 21));
      }
    });

    test('even: تُحصر الأيام بين ١ و٦٠٤', () {
      expect(KhatmaPlan.even(0).days, 1);
      expect(KhatmaPlan.even(5000).days, 604);
    });

    test('fromEnds: يرفض النهايات غير الصالحة', () {
      expect(KhatmaPlan.tryFromEnds([10, 5, 604]), isNull);
      expect(KhatmaPlan.tryFromEnds([10, 20]), isNull);
      expect(KhatmaPlan.tryFromEnds([]), isNull);
      expect(KhatmaPlan.tryFromEnds([100, 605]), isNull);
      expect(KhatmaPlan.tryFromEnds('x'), isNull);
      expect(KhatmaPlan.tryFromEnds([300, 604])?.days, 2);
      expect(() => KhatmaPlan.fromEnds([1, 2]), throwsArgumentError);
    });

    test('snapped: ينتهي اليوم عند حد قريب إن وُجد، وتبقى الخطة صالحة', () {
      final bounds = [20, 41, 61, 80, 100, 130, 200, 300, 400, 500, 599];
      final p = KhatmaPlan.snapped(30, bounds);
      _valid(p, 30);
      // اليوم الأول يستهدف الصفحة ٢٠ وهي حد.
      expect(p.endOf(1), 20);
      for (final n in [1, 3, 10, 30, 100, 604]) {
        _valid(KhatmaPlan.snapped(n, bounds), n);
        _valid(KhatmaPlan.snapped(n, const []), n);
      }
    });

    test('endRange و withEnd: تعديل نهاية يوم يعيد توزيع الباقي', () {
      final p = KhatmaPlan.even(10);
      final r = p.endRange(3);
      expect(r.min, p.startOf(3));
      expect(r.max, kMushafPages - 7);
      final q = p.withEnd(3, 200);
      _valid(q, 10);
      expect(q.endOf(3), 200);
      expect(q.endOf(2), p.endOf(2)); // ما قبله ثابت
      // غير ممكن: خارج المدى أو آخر يوم.
      expect(p.withEnd(3, r.max + 1).ends, p.ends);
      expect(p.withEnd(3, r.min - 1).ends, p.ends);
      expect(p.withEnd(10, 604).ends, p.ends);
      // أقصى قيمة تُبقي صفحة لكل يوم لاحق.
      final m = p.withEnd(3, r.max);
      _valid(m, 10);
      for (var d = 4; d <= 10; d++) {
        expect(m.pagesOf(d), 1);
      }
    });
  });

  group('Khatma', () {
    final start = DateTime(2026, 12, 1);
    Khatma make({Set<int> done = const {}, DateTime? finished}) => Khatma(
          id: 'a',
          name: 'ختمة',
          start: start,
          plan: KhatmaPlan.even(10),
          doneDays: done,
          reminderMinutes: 360,
          createdAt: DateTime(2026, 11, 30, 10),
          finishedAt: finished,
        );

    test('التواريخ والأيام', () {
      final k = make();
      expect(k.end, DateTime(2026, 12, 10));
      expect(k.dayOn(DateTime(2026, 12, 1, 23)), 1);
      expect(k.dayOn(DateTime(2026, 12, 4)), 4);
      expect(k.dayOn(DateTime(2026, 11, 30)), 0);
      expect(k.hasStarted(DateTime(2026, 11, 30)), isFalse);
      expect(k.currentDay(DateTime(2027, 1, 1)), 10);
      expect(k.currentDay(DateTime(2026, 1, 1)), 1);
    });

    test('الأيام الفائتة والتقدّم', () {
      final k = make(done: {1});
      expect(k.missedDays(DateTime(2026, 12, 4)), 2); // اليومان ٢ و٣
      expect(k.missedDays(DateTime(2026, 12, 1)), 0);
      expect(k.pagesRead, k.plan.pagesOf(1));
      expect(k.progress, closeTo(k.plan.pagesOf(1) / kMushafPages, 1e-9));
      expect(k.nextUndoneDay, 2);
    });

    test('toggleDay: يُسجَّل الإتمام عند آخر يوم ويُلغى بالتراجع', () {
      var k = make(done: {for (var d = 1; d <= 9; d++) d});
      expect(k.finished, isFalse);
      final at = DateTime(2026, 12, 9, 8);
      k = k.toggleDay(10, now: at);
      expect(k.finished, isTrue);
      expect(k.finishedAt, at);
      expect(k.progress, 1.0);
      expect(k.nextUndoneDay, isNull);
      k = k.toggleDay(10);
      expect(k.finished, isFalse);
      expect(k.doneDays.contains(10), isFalse);
      expect(k.toggleDay(99).doneDays, k.doneDays);
    });

    test('JSON ذهابًا وإيابًا', () {
      final k = make(done: {1, 2}, finished: DateTime(2026, 12, 9));
      final back = Khatma.fromJson(k.toJson())!;
      expect(back.id, k.id);
      expect(back.name, k.name);
      expect(back.start, k.start);
      expect(back.plan.ends, k.plan.ends);
      expect(back.doneDays, k.doneDays);
      expect(back.reminderMinutes, 360);
      expect(back.finishedAt, DateTime(2026, 12, 9));
      expect(Khatma.fromJson({'id': 'x'}), isNull);
      expect(Khatma.fromJson('zzz'), isNull);
    });

    test('KhatmaList: الجارية والمكتملة وupsert وremove', () {
      final a = make();
      final b = make(finished: DateTime(2026, 12, 9)).copyWith(name: 'ب');
      var l = const KhatmaList().upsert(a);
      expect(l.active.length, 1);
      expect(l.completed, isEmpty);
      l = l.upsert(Khatma(
        id: 'b',
        name: 'ب',
        start: start,
        plan: b.plan,
        createdAt: DateTime(2026, 12, 2),
        finishedAt: DateTime(2026, 12, 9),
      ));
      expect(l.completed.single.id, 'b');
      expect(l.byId('a'), isNotNull);
      l = l.upsert(a.copyWith(name: 'جديد'));
      expect(l.items.length, 2);
      expect(l.byId('a')!.name, 'جديد');
      expect(l.remove('a').items.single.id, 'b');
    });

    test('KhatmaStore: حفظ وقراءة، وملف تالف يعطي قائمة فارغة', () async {
      final dir = await Directory.systemTemp.createTemp('khatma_store');
      addTearDown(() => dir.delete(recursive: true));
      final f = File('${dir.path}/k.json');
      final s = KhatmaStore(f);
      expect((await s.load()).items, isEmpty);
      await s.save(const KhatmaList().upsert(make(done: {3})));
      final l = await s.load();
      expect(l.items.single.doneDays, {3});
      await f.writeAsString('{ not json');
      expect((await s.load()).items, isEmpty);
    });
  });
}
