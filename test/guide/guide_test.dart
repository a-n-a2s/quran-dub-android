// دليل الصلاة والحج والعمرة: سلامة البيانات والشاشات.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_dub/guide/guide_data.dart';
import 'package:quran_dub/l10n/strings.dart';
import 'package:quran_dub/screens/guide_screen.dart';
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

/// نص خام لمفتاح ترجمة مفقود (مثل `guide.title`) لا جملة عادية تحوي «guide.».
bool _isRawKey(Widget w) => w is Text && RegExp(r'^guide\.[A-Za-z]').hasMatch(w.data ?? '');

void main() {
  final data = GuideData.parse(File('assets/guide/guide.json').readAsStringSync());

  setUp(() => UsageTracker.instance.enabled = false);
  tearDown(() => UsageTracker.instance.enabled = true);

  group('البيانات', () {
    test('أربعة أقسام بخطوات فريدة وكاملة بأربع لغات', () {
      expect(data.sections, ['wudu', 'prayer', 'umrah', 'hajj']);
      expect(data.steps.length, 40);
      expect({for (final s in data.steps) s.id}.length, 40);
      for (final sec in data.sections) {
        expect(data.of(sec), isNotEmpty, reason: sec);
      }
      for (final s in data.steps) {
        for (final l in ['ar', 'en', 'ms', 'id']) {
          expect(s.title(l).trim(), isNotEmpty, reason: '${s.id} $l');
          expect(s.body(l).trim().length, greaterThan(10), reason: '${s.id} $l');
        }
        expect(s.reference('ar').trim(), isNotEmpty, reason: s.id);
        expect(s.reference('en').trim(), isNotEmpty, reason: s.id);
        if (s.hasDua) {
          expect(s.duaAr!.trim(), isNotEmpty);
          for (final l in ['en', 'ms', 'id']) {
            expect(s.duaTranslation(l)!.trim(), isNotEmpty, reason: '${s.id} $l');
          }
          expect(s.duaTranslation('ar'), isNull);
        }
      }
    });

    test('الأدعية الأساسية موجودة بالنص المروي', () {
      String dua(String id) => data.steps.firstWhere((s) => s.id == id).duaAr!;
      expect(dua('u2'), contains('لَبَّيْكَ اللَّهُمَّ لَبَّيْكَ'));
      expect(dua('p5'), 'سُبْحَانَ رَبِّيَ الْعَظِيمِ');
      expect(dua('p7'), 'سُبْحَانَ رَبِّيَ الْأَعْلَى');
      expect(dua('u5'), contains('رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً'));
    });

    test('المرجع بالعربية وباللاتينية مختلفان', () {
      final s = data.steps.first;
      expect(s.reference('ar'), isNot(s.reference('en')));
      expect(s.reference('ms'), s.reference('en'));
    });
  });

  group('الواجهة', () {
    Future<void> phone(WidgetTester t) async {
      t.view.physicalSize = const Size(412 * 2, 915 * 2);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
    }

    testWidgets('الأقسام الأربعة وفتح قسم', (t) async {
      await phone(t);
      await t.pumpWidget(_app(AppLang.en, GuideScreen(dataForTest: data)));
      await t.pumpAndSettle();
      for (final s in data.sections) {
        expect(find.byKey(Key('guide-sec-$s')), findsOneWidget, reason: s);
      }
      expect(find.byKey(const Key('guide-sources')), findsOneWidget);
      await t.tap(find.byKey(const Key('guide-sec-prayer')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('guide-progress')), findsOneWidget);
      expect(find.text('0 of 12 done'), findsOneWidget);
      // الخطوة الأولى مفتوحة.
      expect(find.byKey(const Key('guide-body-p1')), findsOneWidget);
    });

    testWidgets('خط زمني: فتح خطوة بدعائها، تعليم منجزة، تقدّم، إعادة', (t) async {
      await phone(t);
      final steps = data.of('prayer');
      await t.pumpWidget(_app(AppLang.ms, GuideSectionScreen(section: 'prayer', steps: steps)));
      await t.pumpAndSettle();
      // فتح خطوة الركوع يعرض الدعاء بالعربية وترجمته الملايوية.
      await t.scrollUntilVisible(find.byKey(const Key('guide-step-p5')), 200,
          scrollable: find.byType(Scrollable).first, maxScrolls: 30);
      await t.tap(find.byKey(const Key('guide-step-p5')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('guide-dua-p5')), findsOneWidget);
      expect(find.text('Maha Suci Tuhanku Yang Maha Agung'), findsOneWidget);
      expect(find.textContaining('Sumber: '), findsOneWidget);
      // الطيّ بالضغط مرة ثانية.
      await t.ensureVisible(find.byKey(const Key('guide-step-p5')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('guide-step-p5')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('guide-dua-p5')), findsNothing);

      // تعليم أولى كمنجزة ينقل الفتح للتالية ويحدّث التقدم.
      await t.scrollUntilVisible(find.byKey(const Key('guide-check-p1')), -200,
          scrollable: find.byType(Scrollable).first, maxScrolls: 30);
      await t.tap(find.byKey(const Key('guide-check-p1')));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.byKey(const Key('guide-progress')), -300,
          scrollable: find.byType(Scrollable).first, maxScrolls: 40);
      expect(find.text('1 daripada 12 selesai'), findsOneWidget);
      expect(find.byKey(const Key('guide-body-p2')), findsOneWidget);
      expect(find.byKey(const Key('guide-body-p1')), findsNothing);

      await t.tap(find.byKey(const Key('guide-reset')));
      await t.pumpAndSettle();
      expect(find.text('0 daripada 12 selesai'), findsOneWidget);
    });

    testWidgets('العربية بلا ترجمة دعاء، وبلا مفاتيح خام بكل اللغات', (t) async {
      await phone(t);
      await t.pumpWidget(_app(AppLang.ar, GuideSectionScreen(section: 'wudu', steps: data.of('wudu'))));
      await t.pumpAndSettle();
      expect(find.byWidgetPredicate(_isRawKey), findsNothing);
      for (final lang in AppLang.values) {
        await t.pumpWidget(_app(lang, GuideScreen(dataForTest: data)));
        await t.pumpAndSettle();
        expect(find.byWidgetPredicate(_isRawKey), findsNothing, reason: lang.code);
      }
    });

    testWidgets('إكمال كل خطوات قسم يعرض رسالة الإتمام', (t) async {
      await phone(t);
      final steps = data.of('wudu');
      await t.pumpWidget(_app(AppLang.en, GuideSectionScreen(section: 'wudu', steps: steps)));
      await t.pumpAndSettle();
      for (final s in steps) {
        final f = find.byKey(Key('guide-check-${s.id}'));
        await t.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
        await t.tap(f);
        await t.pumpAndSettle();
      }
      await t.scrollUntilVisible(find.byKey(const Key('guide-progress')), -300,
          scrollable: find.byType(Scrollable).first, maxScrolls: 40);
      expect(find.text('All steps completed. May Allah accept it from you.'), findsOneWidget);
    });
  });
}
