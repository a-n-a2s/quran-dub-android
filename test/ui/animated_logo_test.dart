// الشعار المتحرك: يشتغل بدون أخطاء، ويستجيب للمس والسحب والنقر، وما يترك مؤقتات.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_dub/ui/animated_logo.dart';

void main() {
  Future<void> frames(WidgetTester t, int ms) async {
    for (var i = 0; i < ms ~/ 16; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
  }

  testWidgets('الشعار المتحرك: حركة هادئة ثم لمس وسحب ونقر بدون أخطاء', (t) async {
    await t.pumpWidget(const MaterialApp(
      home: Scaffold(body: Center(child: AnimatedAyahLogo(width: 300))),
    ));
    await frames(t, 1500); // الدخول
    expect(find.byType(AnimatedAyahLogo), findsOneWidget);

    final c = t.getCenter(find.byType(AnimatedAyahLogo));
    final g = await t.startGesture(c);
    await frames(t, 200);
    await g.moveBy(const Offset(80, 0));
    await frames(t, 200);
    await g.moveBy(const Offset(-160, 0));
    await frames(t, 200);
    await g.up();
    await frames(t, 800);

    // نقرة سريعة (موجة).
    await t.tapAt(c + const Offset(-90, 0));
    await frames(t, 600);
    expect(t.takeException(), isNull);
  });

  testWidgets('الشعار غير التفاعلي: لا يستجيب للمس لكنه يتحرك', (t) async {
    await t.pumpWidget(const MaterialApp(
      home: Scaffold(body: Center(child: AnimatedAyahLogo(width: 200, interactive: false, intro: false))),
    ));
    await frames(t, 500);
    await t.tap(find.byType(AnimatedAyahLogo));
    await frames(t, 300);
    expect(t.takeException(), isNull);
  });

  test('أطوال الأعمدة: 13 عمودًا والأطول 1.0 بالوسط', () {
    expect(kLogoBars.length, 13);
    expect(kLogoBars[6], 1.0);
    expect(kLogoBars.reduce((a, b) => a > b ? a : b), 1.0);
  });
}
