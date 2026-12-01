// تبديل الوضع الليلي/النهاري بدائرة تتّسع من الزر: يبدّل الثيم فعلًا، وتختفي
// صورة الشاشة القديمة بعد انتهاء الحركة، ويعمل مرتين متتاليتين.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_dub/ui/app_theme.dart';
import 'package:quran_dub/ui/ayah_widgets.dart';
import 'package:quran_dub/ui/theme_reveal.dart';

void main() {
  testWidgets('مفتاح الوضع يبدّل الثيم بحركة ثم يزيل الطبقة المؤقتة', (t) async {
    var dark = true;
    await t.pumpWidget(StatefulBuilder(
      builder: (ctx, set) => MaterialApp(
        theme: buildAyahTheme(dark: dark),
        themeAnimationDuration: Duration.zero,
        builder: (c, child) => ThemeReveal(child: child!),
        home: Scaffold(
          body: Center(child: ThemeModeToggle(dark: dark, onChanged: (v) => set(() => dark = v))),
        ),
      ),
    ));
    final overlay = find.byKey(const ValueKey('theme-reveal-overlay'));

    Future<void> toggle() async {
      await t.tap(find.byType(ThemeModeToggle));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await t.pump(const Duration(milliseconds: 350));
      await t.pumpAndSettle();
    }

    await toggle();
    expect(dark, isFalse);
    expect(overlay, findsNothing);
    await toggle();
    expect(dark, isTrue);
    expect(overlay, findsNothing);
  });

  testWidgets('بلا ThemeReveal فوقه (مثل بعض الشاشات بالاختبارات) يبدّل فورًا', (t) async {
    var dark = true;
    await t.pumpWidget(MaterialApp(
      home: Scaffold(body: Center(child: ThemeModeToggle(dark: dark, onChanged: (v) => dark = v))),
    ));
    await t.tap(find.byType(ThemeModeToggle));
    await t.pump();
    expect(dark, isFalse);
  });
}
