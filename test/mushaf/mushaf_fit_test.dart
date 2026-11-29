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
}
