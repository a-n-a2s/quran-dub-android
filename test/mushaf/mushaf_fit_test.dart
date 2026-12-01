// حجم خط صفحة المصحف: ضمن الحدود، ومخزَّن بالكاش، وثابت عند الإعادة.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_dub/mushaf/mushaf_data.dart';
import 'package:quran_dub/screens/mushaf/mushaf_fit.dart';
import 'package:quran_dub/screens/mushaf/mushaf_page_view.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late MushafIndex idx;
  setUpAll(() {
    idx = MushafIndex.fromSeedFile('assets/quran/quran_data.json.gz');
  });
  setUp(MushafFit.clear);

  test('fitBox: مقاس منطقة النص أصغر من الصفحة وموجب', () {
    final b = MushafPageView.fitBox(330, 560);
    expect(b.w, greaterThan(200));
    expect(b.w, lessThan(330));
    expect(b.h, greaterThan(300));
    expect(b.h, lessThan(560));
  });

  test('sizeFor: ضمن الحدود، ويتخزّن، والإعادة تعطي النتيجة نفسها', () {
    final b = MushafPageView.fitBox(330, 560);
    for (final page in [1, 2, 3, 50, 293, 604]) {
      expect(MushafFit.cached(page, b.w, b.h), isNull);
      final s = MushafFit.sizeFor(idx, page, b.w, b.h);
      expect(s, inInclusiveRange(8.0, b.w * 0.068), reason: 'page $page');
      expect(MushafFit.cached(page, b.w, b.h), s);
      expect(MushafFit.sizeFor(idx, page, b.w, b.h), s);
    }
  });

  test('الصفحة الأطول (نص كثيف) خطها ليس أكبر من الصفحة القصيرة', () {
    final b = MushafPageView.fitBox(330, 560);
    final short = MushafFit.sizeFor(idx, 1, b.w, b.h); // الفاتحة
    final dense = MushafFit.sizeFor(idx, 50, b.w, b.h);
    expect(dense, lessThanOrEqualTo(short));
  });

  group('MushafZoom (أزرار التكبير)', () {
    test('من الصفحة الكاملة: التكبير يقفز لدرجة أكبر بوضوح، والتصغير مطفأ', () {
      expect(MushafZoom.zoomOut(17, 0), isNull);
      expect(MushafZoom.isZoomed(17, 0), isFalse);
      expect(MushafZoom.zoomIn(17, 0), 20); // 18 قريبة جدًا من 17
      expect(MushafZoom.percent(17, 0), 100);
    });

    test('بالعرض (الصفحة الكاملة صغيرة جدًا) أول تكبير يصير مقروءًا', () {
      expect(MushafZoom.zoomIn(7, 0), 14);
      expect(MushafZoom.percent(7, 14), 200);
    });

    test('التصغير يرجع درجة درجة حتى الصفحة الكاملة (0)', () {
      expect(MushafZoom.zoomOut(17, 28), 25);
      expect(MushafZoom.zoomOut(17, 20), 0);
      expect(MushafZoom.zoomOut(7, 14), 0);
      expect(MushafZoom.zoomOut(7, 16), 14);
    });

    test('الحد الأعلى، والصفحة التي تتسع بخط أكبر من المختار تبقى كاملة', () {
      expect(MushafZoom.zoomIn(17, MushafZoom.levels.last), isNull);
      expect(MushafZoom.effective(21, 18), 21);
      expect(MushafZoom.isZoomed(21, 18), isFalse);
      expect(MushafZoom.zoomIn(21, 18), 25);
    });

    test('سلسلة كاملة: كل تكبير أكبر من السابق، وكل تصغير يعود حتى 0', () {
      for (final fit in [6.5, 9.0, 14.0, 17.0, 20.0]) {
        var z = 0.0;
        final seen = <double>[];
        for (var n = 0; n < 30; n++) {
          final next = MushafZoom.zoomIn(fit, z);
          if (next == null) break;
          expect(MushafZoom.effective(fit, next), greaterThan(MushafZoom.effective(fit, z)));
          seen.add(next);
          z = next;
        }
        expect(z, MushafZoom.levels.last, reason: 'fit $fit');
        for (var n = 0; n < 30 && z != 0; n++) {
          final prev = MushafZoom.zoomOut(fit, z)!;
          expect(prev, lessThan(z));
          z = prev;
        }
        expect(z, 0, reason: 'fit $fit');
      }
    });
  });
}
