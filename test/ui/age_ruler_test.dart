// مسطرة العمر (أُعيد بناؤها للسلاسة): السحب يتبع الإصبع، والرمية تستقر على رقم
// صحيح ضمن الحدود، و"الاستقرار" يُبلَّغ مرة واحدة، والتغيير من الخارج يحرّكها.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_dub/ui/age_ruler.dart';
import 'package:quran_dub/ui/app_theme.dart';

void main() {
  late List<int> live;
  late List<int> settled;

  Widget app(int value) => MaterialApp(
        theme: buildAyahTheme(dark: true),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 360,
              child: AgeRulerPicker(
                min: 10,
                max: 100,
                value: value,
                onChanged: live.add,
                onSettled: settled.add,
              ),
            ),
          ),
        ),
      );

  setUp(() {
    live = [];
    settled = [];
  });

  testWidgets('السحب ببطء: كل شرطة (16px) = سنة، ويستقر على رقم صحيح', (t) async {
    await t.pumpWidget(app(27));
    final g = await t.startGesture(t.getCenter(find.byType(AgeRulerPicker)));
    for (var i = 0; i < 16; i++) {
      await g.moveBy(const Offset(-10, 0));
      await t.pump(const Duration(milliseconds: 40));
    }
    await t.pump(const Duration(milliseconds: 400)); // توقّف قبل الرفع (بلا رمية)
    await g.up();
    await t.pumpAndSettle();
    // 160px لليسار ≈ 10 سنوات (مع هامش لمسافة بدء السحب).
    expect(settled, hasLength(1));
    expect(settled.single, inInclusiveRange(35, 37));
    expect(live.last, settled.single);
    // كل رقم مرّ مرة واحدة بالترتيب.
    for (var i = 1; i < live.length; i++) {
      expect(live[i], live[i - 1] + 1);
    }
  });

  testWidgets('الرمية القوية تتباطأ وتقف على رقم ضمن الحدود', (t) async {
    await t.pumpWidget(app(27));
    await t.fling(find.byType(AgeRulerPicker), const Offset(-300, 0), 3000);
    await t.pumpAndSettle();
    expect(settled, hasLength(1));
    expect(settled.single, greaterThan(40));
    expect(settled.single, lessThanOrEqualTo(100));

    settled.clear();
    await t.fling(find.byType(AgeRulerPicker), const Offset(400, 0), 9000);
    await t.pumpAndSettle();
    expect(settled.single, 10); // الحد الأدنى بلا تجاوز
  });

  testWidgets('التغيير من الخارج (كتابة الرقم) يحرّك المسطرة إليه', (t) async {
    await t.pumpWidget(app(27));
    await t.pumpWidget(app(60));
    await t.pumpAndSettle();
    expect(live.last, 60);
    expect(settled.last, 60);
  });

  testWidgets('النقر على جهة يذهب إلى الرقم تحت الإصبع', (t) async {
    await t.pumpWidget(app(27));
    final c = t.getCenter(find.byType(AgeRulerPicker));
    await t.tapAt(c + const Offset(48, 0)); // 3 شرطات يمين الوسط
    await t.pumpAndSettle();
    expect(settled.last, 30);
  });
}
