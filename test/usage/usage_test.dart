// بيانات الاستخدام والمتتبِّع وشاشة الإحصائيات.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_dub/khatma/khatma.dart';
import 'package:quran_dub/khatma/khatma_repository.dart';
import 'package:quran_dub/l10n/strings.dart';
import 'package:quran_dub/screens/stats_screen.dart';
import 'package:quran_dub/ui/app_theme.dart';
import 'package:quran_dub/usage/usage_data.dart';
import 'package:quran_dub/usage/usage_tracker.dart';

class _MemStore extends UsageStore {
  _MemStore() : super(File('unused.json'));
  @override
  Future<UsageData> load() async => UsageData();
  @override
  Future<void> save(UsageData d) async {}
}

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
  final today = DateTime(2026, 12, 2, 12);

  group('UsageData', () {
    test('تجميع الثواني والصفحات والعدّادات بالمدى', () {
      final u = UsageData();
      u.addSeconds('mushaf', 600, DateTime(2026, 12, 1));
      u.addSeconds('adhkar', 120, DateTime(2026, 12, 1));
      u.addSeconds('mushaf', 60, DateTime(2026, 12, 2));
      expect(u.addPage(5, DateTime(2026, 12, 2)), isTrue);
      expect(u.addPage(5, DateTime(2026, 12, 2)), isFalse);
      expect(u.addPage(0, DateTime(2026, 12, 2)), isFalse);
      expect(u.addPage(605, DateTime(2026, 12, 2)), isFalse);
      u.addCount('tasbih', 33, DateTime(2026, 12, 2));
      expect(u.seconds(DateTime(2026, 12, 1), DateTime(2026, 12, 2)), 780);
      expect(u.seconds(DateTime(2026, 12, 1), DateTime(2026, 12, 2), 'mushaf'), 660);
      expect(u.featureTotals(DateTime(2026, 12, 1), DateTime(2026, 12, 1)), {'mushaf': 600, 'adhkar': 120});
      expect(u.pages(DateTime(2026, 11, 1), DateTime(2026, 12, 31)), 1);
      expect(u.allCount('tasbih'), 33);
      expect(u.activeDays(DateTime(2026, 11, 28), DateTime(2026, 12, 2)), 2);
      expect(u.allSeconds, 780);
    });

    test('السلسلة: تنتهي اليوم أو أمس، وأطول سلسلة', () {
      final u = UsageData();
      for (final d in [1, 2, 3, 10, 11]) {
        u.addSeconds('mushaf', 30, DateTime(2026, 11, d));
      }
      expect(u.streak(DateTime(2026, 11, 11)), 2);
      expect(u.streak(DateTime(2026, 11, 12)), 2); // اليوم بلا نشاط بعد: نعدّ من أمس
      expect(u.streak(DateTime(2026, 11, 14)), 0);
      expect(u.bestStreak, 3);
      expect(UsageData().bestStreak, 0);
    });

    test('JSON ذهابًا وإيابًا ويتجاهل التالف', () {
      final u = UsageData();
      u.addSeconds('duas', 90, DateTime(2026, 12, 2));
      u.addPage(7, DateTime(2026, 12, 2));
      u.addCount('tasbih', 5, DateTime(2026, 12, 2));
      final back = UsageData.fromJson(u.toJson());
      expect(back.on(DateTime(2026, 12, 2))!.secs, {'duas': 90});
      expect(back.on(DateTime(2026, 12, 2))!.pages, {7});
      expect(back.allCount('tasbih'), 5);
      expect(UsageData.fromJson('x').days, isEmpty);
      expect(UsageData.fromJson({'days': {'bad': {}, '2026-12-02': {'s': {'a': -3, 'b': 'x'}}}}).allSeconds, 0);
    });

    test('UsageStore: حفظ وقراءة وتلف', () async {
      final dir = await Directory.systemTemp.createTemp('usage_store');
      addTearDown(() => dir.delete(recursive: true));
      final f = File('${dir.path}/u.json');
      final s = UsageStore(f);
      expect((await s.load()).days, isEmpty);
      final u = UsageData()..addSeconds('mushaf', 10, DateTime(2026, 12, 2));
      await s.save(u);
      expect((await s.load()).allSeconds, 10);
      await f.writeAsString('{{');
      expect((await s.load()).days, isEmpty);
    });
  });

  group('UsageTracker', () {
    late DateTime now;
    setUp(() {
      now = today;
      final t = UsageTracker.instance;
      t.storeForTest = _MemStore();
      t.enabled = true;
      t.clock = () => now;
    });

    test('جلسة: تُحتسب ثواني بين البدء والإيقاف على الخاصية', () {
      final t = UsageTracker.instance;
      final tok = Object();
      t.start(tok, 'adhkar');
      now = now.add(const Duration(seconds: 95));
      expect(t.openSeconds('adhkar'), 95);
      t.stop(tok);
      expect(t.data.seconds(today, today, 'adhkar'), 95);
      t.stop(tok); // ثانية بلا أثر
      expect(t.data.seconds(today, today), 95);
    });

    test('حدّ أقصى للجلسة، وبلا ثواني لا شيء', () {
      final t = UsageTracker.instance;
      final a = Object(), b = Object();
      t.start(a, 'mushaf');
      now = now.add(const Duration(hours: 10));
      t.stop(a);
      expect(t.data.seconds(today, now), UsageTracker.maxSessionSecs);
      t.start(b, 'mushaf');
      t.stop(b);
      expect(t.data.seconds(today, now), UsageTracker.maxSessionSecs);
    });

    test('الصفحات مرة واحدة باليوم، والعدّادات، والتعطيل', () {
      final t = UsageTracker.instance;
      t.pageRead(10);
      t.pageRead(10);
      t.pageRead(11);
      t.addCount('tasbih', 33);
      expect(t.data.pages(today, today), 2);
      expect(t.data.allCount('tasbih'), 33);
      t.enabled = false;
      t.pageRead(12);
      t.addCount('tasbih', 5);
      expect(t.data.pages(today, today), 2);
      expect(t.data.allCount('tasbih'), 33);
    });
  });

  group('الفترات', () {
    test('statsRange: يوم وأسبوع (يبدأ بالسبت) وشهر وسنة', () {
      final wed = DateTime(2026, 12, 2); // أربعاء
      expect(statsRange(StatsPeriod.day, wed).from, wed);
      final w = statsRange(StatsPeriod.week, wed);
      expect(w.from, DateTime(2026, 11, 28)); // سبت
      expect(w.to, DateTime(2026, 12, 4));
      final sat = statsRange(StatsPeriod.week, DateTime(2026, 11, 28));
      expect(sat.from, DateTime(2026, 11, 28));
      final m = statsRange(StatsPeriod.month, wed);
      expect(m.from, DateTime(2026, 12, 1));
      expect(m.to, DateTime(2026, 12, 31));
      expect(statsRange(StatsPeriod.month, DateTime(2028, 2, 10)).to, DateTime(2028, 2, 29));
      final y = statsRange(StatsPeriod.year, wed);
      expect(y.from, DateTime(2026, 1, 1));
      expect(y.to, DateTime(2026, 12, 31));
    });

    test('shiftAnchor', () {
      final a = DateTime(2026, 1, 31);
      expect(shiftAnchor(StatsPeriod.day, a, 1), DateTime(2026, 2, 1));
      expect(shiftAnchor(StatsPeriod.week, a, -1), DateTime(2026, 1, 24));
      expect(shiftAnchor(StatsPeriod.month, a, 1), DateTime(2026, 2, 1));
      expect(shiftAnchor(StatsPeriod.year, a, -1), DateTime(2025, 1, 1));
    });
  });

  group('الواجهة', () {
    setUp(() {
      final t = UsageTracker.instance;
      t.storeForTest = _MemStore();
      t.enabled = true;
      t.clock = () => today;
      t.data
        ..addSeconds('mushaf', 1800, today)
        ..addSeconds('adhkar', 600, today)
        ..addSeconds('duas', 300, DateTime(2026, 12, 1))
        ..addPage(3, today)
        ..addPage(4, today);
      t.changes.value++;
      KhatmaRepository.instance.list.value = KhatmaList.empty;
    });

    Future<void> phone(WidgetTester t) async {
      t.view.physicalSize = const Size(412 * 2, 915 * 2);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
    }

    testWidgets('البطاقة: وقت اليوم والصفحات والسلسلة', (t) async {
      await phone(t);
      KhatmaRepository.instance.syncRemindersEnabled = false;
      await t.pumpWidget(_app(AppLang.en, const Scaffold(body: StatsFeatureCard())));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('home-stats-card')), findsOneWidget);
      expect(find.text('40 min'), findsOneWidget); // 1800 + 600 ثانية
      expect(find.text('2'), findsWidgets); // صفحتان وسلسلة يومين
      expect(find.byKey(const Key('home-stats-chart')), findsOneWidget);
    });

    testWidgets('الصفحة: أسبوع افتراضي، جدول الخصائص، تصفية بالضغط، تنقّل وفترات', (t) async {
      await phone(t);
      await t.pumpWidget(_app(AppLang.en, const StatsScreen()));
      await t.pumpAndSettle();
      expect(find.text('Statistics'), findsOneWidget);
      expect(find.byKey(const Key('stats-row-mushaf')), findsOneWidget);
      expect(find.byKey(const Key('stats-row-adhkar')), findsOneWidget);
      expect(find.byKey(const Key('stats-row-duas')), findsOneWidget);
      expect(find.byKey(const Key('stats-row-tasbih')), findsNothing);
      expect(find.text('45 min'), findsOneWidget); // الإجمالي 2700 ثانية

      // الضغط على عمود يعرض تلميحه.
      await t.tap(find.byKey(const Key('stats-bar-4')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('stats-tip')), findsOneWidget);

      // تصفية بخاصية.
      await t.tap(find.byKey(const Key('stats-row-mushaf')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('stats-row-mushaf')));
      await t.pumpAndSettle();

      // الفترة التالية معطّلة الآن، والسابقة تفرّغ الجدول.
      expect(t.widget<IconButton>(find.byKey(const Key('stats-next'))).onPressed, isNull);
      await t.tap(find.byKey(const Key('stats-prev')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('stats-empty')), findsOneWidget);
      expect(t.widget<IconButton>(find.byKey(const Key('stats-next'))).onPressed, isNotNull);
      await t.tap(find.byKey(const Key('stats-next')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('stats-row-mushaf')), findsOneWidget);

      // الشهر والسنة واليوم.
      for (final label in ['Month', 'Year', 'Day']) {
        await t.tap(find.descendant(of: find.byKey(const Key('stats-period')), matching: find.text(label)));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('stats-chart')), findsOneWidget, reason: label);
      }
      expect(find.byKey(const Key('stats-row-mushaf')), findsOneWidget);
      expect(find.byKey(const Key('stats-row-duas')), findsNothing); // يوم ١٢-٠٢ بلا أدعية
    });

    testWidgets('الإنجازات تظهر مع تقدّمها', (t) async {
      await phone(t);
      await t.pumpWidget(_app(AppLang.en, const StatsScreen()));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.byKey(const Key('stats-ach-tasbih1000')), 300,
          scrollable: find.byType(Scrollable).first, maxScrolls: 50);
      expect(find.byKey(const Key('stats-ach-pages100')), findsOneWidget);
      expect(find.text('2 / 100'), findsOneWidget);
    });

    testWidgets('عربي وبلا مفاتيح خام بالأربع لغات', (t) async {
      await phone(t);
      for (final lang in AppLang.values) {
        await t.pumpWidget(_app(lang, const StatsScreen()));
        await t.pumpAndSettle();
        expect(find.textContaining('stats.'), findsNothing, reason: lang.code);
      }
      await t.pumpWidget(_app(AppLang.ar, const StatsScreen()));
      await t.pumpAndSettle();
      expect(find.text('الإحصائيات'), findsOneWidget);
    });
  });
}
