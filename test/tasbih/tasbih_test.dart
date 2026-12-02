// المسبحة الإلكترونية: النموذج (مراحل، دورات، تراجع، حفظ) والشاشة.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_dub/l10n/strings.dart';
import 'package:quran_dub/screens/tasbih_screen.dart';
import 'package:quran_dub/tasbih/tasbih_model.dart';
import 'package:quran_dub/tasbih/tasbih_repository.dart';
import 'package:quran_dub/ui/app_theme.dart';
import 'package:quran_dub/usage/usage_tracker.dart';

class _MemStore extends TasbihStore {
  TasbihState saved = const TasbihState();
  _MemStore() : super(File('unused.json'));

  @override
  Future<TasbihState> load() async => saved;

  @override
  Future<void> save(TasbihState s) async => saved = s;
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

TasbihState _tapN(TasbihState s, int n) {
  for (var i = 0; i < n; i++) {
    s = s.tap().$1;
  }
  return s;
}

void main() {
  setUp(() => UsageTracker.instance.enabled = false);
  tearDown(() => UsageTracker.instance.enabled = true);

  group('النموذج', () {
    test('بعد الصلاة: ٣٣ ثم ٣٣ ثم ٣٣ ثم تمام المئة بالتهليل', () {
      var s = const TasbihState();
      expect(s.preset.stages.map((e) => e.target), [33, 33, 33, 1]);
      var (n, o) = s.tap();
      expect(o, TapOutcome.none);
      s = _tapN(s, 32);
      (n, o) = s.tap();
      expect(o, TapOutcome.stageDone);
      expect(n.stage, 1);
      expect(n.count, 0);
      s = _tapN(n, 33 + 33);
      expect(s.stage, 3);
      (n, o) = s.tap();
      expect(o, TapOutcome.roundDone);
      expect(n.roundsDone, 1);
      expect(n.stage, 0);
      expect(n.total, 100);
    });

    test('قبل النوم ٣٣+٣٣+٣٤', () {
      final s = const TasbihState().selectPreset('beforeSleep');
      expect(s.preset.total, 100);
      final end = _tapN(s, 99);
      final (n, o) = end.tap();
      expect(o, TapOutcome.roundDone);
      expect(n.roundsDone, 1);
    });

    test('العدّاد الحر والهدف المخصص ويُقيَّد', () {
      var s = const TasbihState().selectPreset('free').withTarget(5);
      expect(s.target, 5);
      s = _tapN(s, 4);
      final (n, o) = s.tap();
      expect(o, TapOutcome.roundDone);
      expect(n.roundsDone, 1);
      expect(const TasbihState().withTarget(0).customTarget, 1);
      expect(const TasbihState().withTarget(999999).customTarget, kMaxCustomTarget);
    });

    test('النقاط: حتى ١٠٠ وتتناسب عند الهدف الأكبر', () {
      var s = const TasbihState().selectPreset('free').withTarget(500);
      expect(s.dotCount, 100);
      s = _tapN(s, 250);
      expect(s.litDots, 50);
      final t = const TasbihState().selectPreset('subhan33');
      expect(_tapN(t, 10).litDots, 10);
      expect(t.dotCount, 33);
    });

    test('التراجع عبر المراحل والدورات', () {
      var s = _tapN(const TasbihState(), 34); // مرحلة ٢، عدد ١
      s = s.undo();
      expect(s.stage, 1);
      expect(s.count, 0);
      s = s.undo();
      expect(s.stage, 0);
      expect(s.count, 32);
      expect(s.total, 32);
      final done = const TasbihState().selectPreset('salawat10');
      final fin = _tapN(done, 10);
      expect(fin.roundsDone, 1);
      final back = fin.undo();
      expect(back.roundsDone, 0);
      expect(back.count, 9);
      expect(const TasbihState().undo().total, 0);
    });

    test('إعادة العدّ لا تمسّ الدورات والمجاميع', () {
      final s = _tapN(const TasbihState().selectPreset('salawat10'), 13).resetCurrent();
      expect(s.count, 0);
      expect(s.roundsDone, 1);
      expect(s.total, 13);
    });

    test('تغيير الذكر يصفّر العدّ الحالي ويحفظ المجاميع', () {
      final s = _tapN(const TasbihState(), 5).selectPreset('tahlil100');
      expect(s.count, 0);
      expect(s.total, 5);
      expect(s.preset.id, 'tahlil100');
      expect(const TasbihState().selectPreset('????').presetId, kTasbihPresets.first.id);
    });

    test('الحفظ والاسترجاع JSON وتحمل البيانات التالفة', () {
      var s = _tapN(const TasbihState().selectPreset('salawat10'), 12);
      s = s.copyWith(shape: TasbihShape.rect, volumeKeys: true);
      final back = TasbihState.fromJson(s.toJson());
      expect(back.presetId, 'salawat10');
      expect(back.count, 2);
      expect(back.roundsDone, 1);
      expect(back.total, 12);
      expect(back.shape, TasbihShape.rect);
      expect(back.volumeKeys, isTrue);
      expect(TasbihState.fromJson('x').presetId, kDefaultPreset);
      expect(TasbihState.fromJson({'preset': 'zzz', 'count': -4, 'stage': 99}).count, greaterThanOrEqualTo(0));
    });

    test('المسارات المعدّة: كل مرحلة بذكر ومفتاح نص وعدد موجب', () {
      for (final p in kTasbihPresets) {
        expect(p.stages, isNotEmpty);
        for (final st in p.stages) {
          expect(st.target, greaterThan(0));
        }
        if (!p.isFree) expect(p.refAr, isNotEmpty);
      }
      expect({for (final p in kTasbihPresets) p.id}.length, kTasbihPresets.length);
    });

    test('الهندسة: النقاط على المحيط بعددها', () {
      const rc = Rect.fromLTWH(0, 0, 200, 120);
      for (final n in [1, 10, 33, 100]) {
        expect(tasbihDotPositions(rc, 34, n).length, n);
      }
      final first = tasbihDotPositions(const Rect.fromLTWH(0, 0, 100, 100), 50, 4).first;
      expect(first.dy, lessThan(50)); // أول نقطة بالنصف العلوي من اليمين
      expect(first.dx, greaterThan(50));
    });
  });

  group('الشاشة', () {
    late _MemStore store;
    final repo = TasbihRepository.instance;

    setUp(() {
      store = _MemStore();
      repo.storeForTest = store;
    });

    Future<void> press(WidgetTester t, String key) async {
      await t.ensureVisible(find.byKey(Key(key)));
      await t.pumpAndSettle();
      await t.tap(find.byKey(Key(key)));
    }

    Future<void> open(WidgetTester t, AppLang lang) async {
      t.view.physicalSize = const Size(824, 1830);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      await t.pumpWidget(_app(lang, const TasbihScreen()));
      await t.pumpAndSettle();
    }

    for (final lang in AppLang.values) {
      testWidgets('تعرض العدّاد بلغة ${lang.name} وتزيد عند الضغط', (t) async {
        await open(t, lang);
        expect(find.byKey(const Key('tasbih-pad')), findsOneWidget);
        await press(t, 'tasbih-pad');
        await t.pump(const Duration(milliseconds: 400));
        expect(repo.state.value.count, 1);
        await press(t, 'tasbih-pad');
        await t.pump(const Duration(milliseconds: 400));
        expect(repo.state.value.count, 2);
        expect(repo.state.value.total, 2);
        await t.pumpAndSettle();
        expect(tester(t), isNull);
      });
    }

    testWidgets('اختيار الذكر والشكل والتراجع وإعادة العدّ', (t) async {
      await open(t, AppLang.ar);
      await press(t, 'tasbih-preset-salawat10');
      await t.pumpAndSettle();
      expect(repo.state.value.presetId, 'salawat10');
      await press(t, 'tasbih-shape-square');
      await t.pumpAndSettle();
      expect(repo.state.value.shape, TasbihShape.square);
      await press(t, 'tasbih-shape-rect');
      await t.pumpAndSettle();
      expect(repo.state.value.shape, TasbihShape.rect);
      for (var i = 0; i < 3; i++) {
        await press(t, 'tasbih-pad');
        await t.pump(const Duration(milliseconds: 300));
      }
      await t.pumpAndSettle();
      expect(repo.state.value.count, 3);
      await press(t, 'tasbih-undo');
      await t.pumpAndSettle();
      expect(repo.state.value.count, 2);
      await press(t, 'tasbih-reset');
      await t.pumpAndSettle();
      await press(t, 'tasbih-reset-yes');
      await t.pumpAndSettle();
      expect(repo.state.value.count, 0);
      expect(repo.state.value.total, 2);
    });

    testWidgets('إتمام دورة يزيد عدد الدورات', (t) async {
      store.saved = const TasbihState(presetId: 'salawat10', count: 9);
      await open(t, AppLang.en);
      await press(t, 'tasbih-pad');
      await t.pump(const Duration(milliseconds: 100));
      await t.pumpAndSettle(const Duration(milliseconds: 200), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 5));
      expect(repo.state.value.roundsDone, 1);
      expect(repo.state.value.count, 0);
    });

    testWidgets('العدّاد الحر: أهداف سريعة', (t) async {
      store.saved = const TasbihState(presetId: 'free');
      await open(t, AppLang.ms);
      await press(t, 'tasbih-target-100');
      await t.pumpAndSettle();
      expect(repo.state.value.customTarget, 100);
      expect(find.byKey(const Key('tasbih-dhikr')), findsNothing);
    });

    testWidgets('بطاقة الرئيسية تفتح الشاشة', (t) async {
      t.view.physicalSize = const Size(824, 1830);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      await t.pumpWidget(_app(AppLang.id, const Scaffold(body: TasbihFeatureCard())));
      await t.pumpAndSettle();
      await press(t, 'home-tasbih-card');
      await t.pumpAndSettle();
      expect(find.byKey(const Key('tasbih-pad')), findsOneWidget);
    });
  });
}

Object? tester(WidgetTester t) => t.takeException();
