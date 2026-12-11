// اختبار واجهة بوابة الكود على خانة "النسخ التلقائي لآيات القرآن" (نسخة
// الأصدقاء رقم 2): القفل يظهر وهو مغلق، وفتح اللوحة عند الكبس، بدون أي اتصال
// فعلي بالخادم (لا تُستدعى redeemAccessCode هنا).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_dub/screens/home_screen.dart';
import 'package:quran_dub/ui/app_settings.dart';

Widget _app(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  setUp(() => AppSettings.autoUnlocked.value = false);
  tearDown(() => AppSettings.autoUnlocked.value = false);

  testWidgets('الخانة مقفلة افتراضيًا: تظهر أيقونة القفل ووسم "بحاجة كود دخول"', (t) async {
    await t.pumpWidget(_app(const AutoTranscribeCard()));
    await t.pump();
    expect(find.byIcon(Icons.lock_outline_rounded), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);
  });

  testWidgets('بعد تفعيل الجهاز: يختفي القفل ويظهر السهم', (t) async {
    AppSettings.autoUnlocked.value = true;
    await t.pumpWidget(_app(const AutoTranscribeCard()));
    await t.pump();
    expect(find.byIcon(Icons.chevron_right_rounded), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline_rounded), findsNothing);
  });

  testWidgets('الكبسة على الخانة المقفلة تفتح لوحة كود الدخول', (t) async {
    await t.pumpWidget(_app(const AutoTranscribeCard()));
    await t.tap(find.byKey(const ValueKey('home-auto-card')));
    await t.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    expect(find.byIcon(Icons.vpn_key_outlined), findsOneWidget);
  });

  testWidgets('تأكيد كود فاضي لا يرسل شيء وتضل اللوحة مفتوحة', (t) async {
    await t.pumpWidget(_app(const AutoTranscribeCard()));
    await t.tap(find.byKey(const ValueKey('home-auto-card')));
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.check_rounded));
    await t.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget); // اللوحة ضلت مفتوحة
    expect(AppSettings.autoUnlocked.value, isFalse);
  });
}
