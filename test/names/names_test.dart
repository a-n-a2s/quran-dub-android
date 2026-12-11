// أسماء الله الحسنى: سلامة البيانات، البحث، اسم اليوم، والشاشات.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_dub/l10n/strings.dart';
import 'package:quran_dub/names/names_data.dart';
import 'package:quran_dub/screens/names_screen.dart';
import 'package:quran_dub/ui/app_theme.dart';
import 'package:quran_dub/usage/usage_tracker.dart';

Widget _app(AppLang lang, Widget home) {
  AppStrings.current = AppStrings(lang);
  return MaterialApp(
    theme: buildAyahTheme(dark: true),
    locale: lang.locale,
    supportedLocales: [for (final x in AppLang.values) x.locale],
    localizationsDelegates: const [
      AppStringsDelegate(),
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: home,
  );
}

void main() {
  final data = NamesData.parse(File('assets/names/names.json').readAsStringSync());

  setUp(() {
    UsageTracker.instance.enabled = false;
    // الحركة المستمرة (دوران الزخرفة) ما بتخلي الشاشة تسكن، فنطفيها هون.
    NameDetailScreen.ambientMotion = false;
  });
  tearDown(() {
    UsageTracker.instance.enabled = true;
    NameDetailScreen.ambientMotion = true;
  });

  group('البيانات', () {
    test('٩٩ اسمًا مرقّمة وفريدة وبمعانٍ بأربع لغات', () {
      expect(data.names.length, 99);
      for (var i = 0; i < 99; i++) {
        final e = data.names[i];
        expect(e.n, i + 1);
        expect(e.ar.trim(), isNotEmpty);
        expect(e.tr.trim(), isNotEmpty);
        // يوم 14: الاسم مشكول، وبدون التشكيل هو نفسه الاسم العادي.
        expect(e.voc, isNot(e.ar), reason: '${e.n}');
        expect(e.voc.replaceAll(RegExp('[\u064B-\u0652\u0670]'), ''), e.ar, reason: '${e.n}');
        for (final l in ['ar', 'en', 'ms', 'id']) {
          expect(e.meaning(l).trim().length, greaterThan(5), reason: '${e.n} $l');
        }
      }
      expect({for (final e in data.names) e.ar}.length, 99);
      expect(data.names.first.ar, 'الله');
      expect(data.names.last.ar, 'الصبور');
    });

    test('المعنى يرجع للإنجليزية إن غابت اللغة', () {
      final e = NameEntry(1, 'ا', 'A', {'en': 'x'});
      expect(e.meaning('ms'), 'x');
      expect(const NameEntry(1, 'ا', 'A', {}).meaning('en'), '');
    });

    test('اسم اليوم: ثابت لليوم، ويتغير مع الأيام ويغطي الأسماء', () {
      final d = DateTime(2026, 12, 2);
      expect(data.ofDay(d).n, data.ofDay(DateTime(2026, 12, 2, 23)).n);
      expect(data.ofDay(d).n, isNot(data.ofDay(DateTime(2026, 12, 3)).n));
      final seen = {for (var i = 0; i < 99; i++) data.ofDay(DateTime(2026, 1, 1 + i)).n};
      expect(seen.length, 99);
    });

    test('البحث: عربي بلا تشكيل ولاتيني ومعنى', () {
      expect(data.search('', 'en').length, 99);
      expect(data.search('الرحمن', 'ar').map((e) => e.n), contains(2));
      expect(data.search('رحمن', 'ar').map((e) => e.n), contains(2));
      expect(data.search('ar-rahman', 'en').single.n, 2);
      expect(data.search('ar rahman', 'en'), isEmpty);
      expect(data.search('forgiver', 'en').map((e) => e.n), contains(15));
      expect(data.search('zzzzzz', 'en'), isEmpty);
      expect(data.search('Pengampun', 'id').map((e) => e.n), contains(15));
    });

    test('نص المشاركة', () {
      final e = data.names[1];
      expect(namesShareText(e, AppLang.ar), '${e.ar}\n${e.meaningAr}');
      expect(namesShareText(e, AppLang.en), '${e.ar} (${e.tr})\n${e.meaning('en')}');
    });
  });

  group('الواجهة', () {
    Future<void> phone(WidgetTester t) async {
      t.view.physicalSize = const Size(412 * 2, 915 * 2);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
    }

    testWidgets('الشبكة: حديث، اسم اليوم، فتح اسم، تقليب، رجوع', (t) async {
      await phone(t);
      await t.pumpWidget(_app(AppLang.en, NamesScreen(dataForTest: data)));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('names-hadith')), findsOneWidget);
      expect(find.byKey(const Key('names-today')), findsOneWidget);
      expect(find.byKey(const Key('names-tile-1')), findsOneWidget);

      await t.tap(find.byKey(const Key('names-tile-2')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('names-big-2')), findsOneWidget);
      expect(find.text('Ar-Rahman'), findsOneWidget);
      expect(find.text('2 of 99'), findsOneWidget);

      await t.tap(find.byKey(const Key('names-next')));
      await t.pumpAndSettle();
      expect(find.text('3 of 99'), findsOneWidget);
      expect(find.byKey(const Key('names-meaning-3')), findsOneWidget);
      await t.tap(find.byKey(const Key('names-prev')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('names-prev')));
      await t.pumpAndSettle();
      expect(find.text('1 of 99'), findsOneWidget);
      expect(t.widget<IconButton>(find.byKey(const Key('names-prev'))).onPressed, isNull);
    });

    testWidgets('يوم 14: الاسم بالنص وكبير، الأسهم بمستوى الزخرفة، والكبسة تعيد الحركة', (t) async {
      await phone(t);
      await t.pumpWidget(_app(AppLang.ar, NameDetailScreen(names: data.names, initial: 1)));
      // أول الحركة: الزخرفة لسا عم تنفتح والاسم صغير.
      await t.pump(const Duration(milliseconds: 120));
      final medallion = find.byKey(const Key('names-medallion-tap-2'));
      final big = find.byKey(const Key('names-big-2'));
      double scale() => t
          .widget<Transform>(find.descendant(of: medallion, matching: find.byType(Transform)).first)
          .transform
          .storage[0];
      expect(scale(), lessThan(0.9));
      await t.pumpAndSettle();
      final m = t.getRect(medallion);
      final name = t.getRect(big);
      // الاسم بنص الزخرفة (مش نازل لتحت).
      expect((name.center.dy - m.center.dy).abs(), lessThan(4));
      expect((name.center.dx - m.center.dx).abs(), lessThan(4));
      expect(name.width, greaterThan(120));
      expect(scale(), closeTo(1, 0.001));
      // الأسهم على الجانبين بمستوى نص الزخرفة.
      for (final k in ['names-prev', 'names-next']) {
        final r = t.getRect(find.byKey(Key(k)));
        expect((r.center.dy - m.center.dy).abs(), lessThan(4), reason: k);
        expect(r.overlaps(m), isFalse, reason: k);
      }
      // كبسة على الاسم تعيد حركة الانفتاح.
      await t.tap(medallion);
      await t.pump(const Duration(milliseconds: 60));
      expect(scale(), lessThan(0.95));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });

    testWidgets('البحث يصفّي ويعرض لا نتائج', (t) async {
      await phone(t);
      await t.pumpWidget(_app(AppLang.en, NamesScreen(dataForTest: data)));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('names-search')), 'ar-rahman');
      await t.pumpAndSettle();
      expect(find.byKey(const Key('names-tile-2')), findsOneWidget);
      expect(find.byKey(const Key('names-tile-3')), findsNothing);
      expect(find.byKey(const Key('names-today')), findsNothing);
      await t.enterText(find.byKey(const Key('names-search')), 'qqqq');
      await t.pumpAndSettle();
      expect(find.byKey(const Key('names-empty')), findsOneWidget);
    });

    testWidgets('المعنى بلغة الواجهة (ms/id/ar)', (t) async {
      await phone(t);
      for (final lang in [AppLang.ms, AppLang.id, AppLang.ar]) {
        await t.pumpWidget(_app(lang, NameDetailScreen(names: data.names, initial: 14)));
        await t.pumpAndSettle();
        final m = t.widget<Text>(find.byKey(const Key('names-meaning-15'))).data;
        final e = data.names[14];
        expect(m, lang == AppLang.ar ? e.meaningAr : e.meaning(lang.code), reason: lang.code);
        expect(find.textContaining('names.'), findsNothing);
      }
    });

    testWidgets('بطاقة الرئيسية تعرض اسم اليوم وتفتح الصفحة', (t) async {
      await phone(t);
      await t.pumpWidget(_app(AppLang.en, Scaffold(body: NamesFeatureCard(dataForTest: data))));
      await t.pumpAndSettle();
      final today = data.ofDay(DateTime.now());
      expect(find.byKey(Key('home-names-today-${today.n}')), findsOneWidget);
      expect(find.text('Names of Allah'), findsOneWidget);
      await t.tap(find.byKey(const Key('home-names-card')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('names-hadith')), findsOneWidget);
    });
  });
}
