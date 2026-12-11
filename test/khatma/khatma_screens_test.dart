// شاشات الختمة: بطاقة مصحفي، الصفحة الفارغة، إنشاء ختمة، التفاصيل، الحذف، والمكتملة.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_dub/khatma/khatma.dart';
import 'package:quran_dub/khatma/khatma_plan.dart';
import 'package:quran_dub/khatma/khatma_repository.dart';
import 'package:quran_dub/l10n/strings.dart';
import 'package:quran_dub/mushaf/mushaf_data.dart';
import 'package:quran_dub/mushaf/mushaf_repository.dart';
import 'package:quran_dub/screens/khatma_screens.dart';
import 'package:quran_dub/ui/app_theme.dart';

/// مخزن بالذاكرة: لا يلمس القرص (ملفات الاختبار الحقيقية تعلّق بزمن الاختبار الوهمي).
class _MemStore extends KhatmaStore {
  KhatmaList saved = KhatmaList.empty;
  _MemStore() : super(File('unused.json'));

  @override
  Future<KhatmaList> load() async => saved;

  @override
  Future<void> save(KhatmaList l) async => saved = l;
}

Widget _app(AppLang lang, Widget home, {ValueNotifier<bool>? dark}) {
  AppStrings.current = AppStrings(lang);
  if (dark != null) {
    return ValueListenableBuilder<bool>(
      valueListenable: dark,
      builder: (_, d, __) => _material(lang, home, d),
    );
  }
  return _material(lang, home, true);
}

Widget _material(AppLang lang, Widget home, bool dark) {
  return MaterialApp(
    theme: buildAyahTheme(dark: dark),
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

/// ينزل بالقائمة حتى يظهر العنصر (القوائم كسولة)، ثم يثبّت الإطار.
Future<void> _reveal(WidgetTester t, Finder f) async {
  await t.scrollUntilVisible(f, 300, scrollable: find.byType(Scrollable).first, maxScrolls: 100);
  await t.pumpAndSettle();
}

void main() {
  late _MemStore store;
  final repo = KhatmaRepository.instance;
  MushafIndex? mushaf;

  setUp(() {
    store = _MemStore();
    repo.syncRemindersEnabled = false;
    repo.storeForTest = store;
    mushaf ??= MushafIndex.fromSeedFile('assets/quran/quran_data.json.gz');
    MushafRepository.instance.indexForTest = mushaf;
  });

  Future<void> phone(WidgetTester t) async {
    t.view.physicalSize = const Size(412 * 2, 915 * 2);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
  }

  Khatma seeded({Set<int> done = const {}, DateTime? finished, int startAgo = 3, String id = 'k1', String name = 'Ramadan'}) {
    final today = dateOnly(DateTime.now());
    return Khatma(
      id: id,
      name: name,
      start: addDays(today, -startAgo),
      plan: KhatmaPlan.even(10),
      doneDays: done,
      createdAt: DateTime.now().subtract(Duration(days: startAgo)),
      finishedAt: finished,
    );
  }

  testWidgets('البطاقة بلا ختمات: رسالة وزر البدء ثم صفحة فارغة فيها إضافة', (t) async {
    await phone(t);
    await t.pumpWidget(_app(AppLang.en, const Scaffold(body: KhatmaEntryCard())));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('khatma-entry-card')), findsOneWidget);
    expect(find.text('Start a Khatma'), findsOneWidget);
    expect(find.text('No active Khatma. Start a new one.'), findsOneWidget);

    await t.tap(find.byKey(const Key('khatma-start-btn')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('khatma-empty')), findsOneWidget);
    expect(find.text('You have no Khatma right now'), findsOneWidget);
    expect(find.text('Add a new Khatma'), findsOneWidget);
    expect(find.byKey(const Key('khatma-no-completed')), findsOneWidget);
  });

  testWidgets('البطاقة بالعربية', (t) async {
    await phone(t);
    await t.pumpWidget(_app(AppLang.ar, const Scaffold(body: KhatmaEntryCard())));
    await t.pumpAndSettle();
    expect(find.text('ابدأ الختمة'), findsOneWidget);
    expect(find.text('ختمتي'), findsOneWidget);
  });

  testWidgets('إنشاء ختمة: مدة ١٠ أيام تعطي ٦١ صفحة يوميًا وتُحفظ', (t) async {
    await phone(t);
    await t.pumpWidget(_app(AppLang.en, const KhatmaHomeScreen()));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('khatma-add')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('khatma-name')), findsOneWidget);
    expect(find.text('Khatma 1'), findsOneWidget);

    expect(find.text('About 21 pages per day'), findsOneWidget); // ٣٠ يومًا افتراضيًا
    await t.tap(find.byKey(const Key('khatma-days-10')));
    await t.pumpAndSettle();
    expect(find.text('About 61 pages per day'), findsOneWidget);

    await t.tap(find.byKey(const Key('khatma-split-surahs')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('khatma-preview')), findsOneWidget);

    await t.enterText(find.byKey(const Key('khatma-name')), 'My Khatma');
    await _reveal(t, find.byKey(const Key('khatma-create')));
    await t.tap(find.byKey(const Key('khatma-create')));
    await t.pumpAndSettle();

    expect(repo.list.value.items.length, 1);
    final k = repo.list.value.items.single;
    expect(k.name, 'My Khatma');
    expect(k.days, 10);
    expect(k.split, KhatmaSplit.surahs);
    expect(k.reminderMinutes, isNull);
    expect(store.saved.items.length, 1);
    // رجعنا للصفحة وفيها البطاقة الجارية.
    expect(find.byKey(Key('khatma-card-${k.id}')), findsOneWidget);
  });


  // يوم 14 (خطأ من جوال أنس): "عدد أيام مخصّص" ثم اختيار أي رقم كان يطلع شاشة
  // حمرا ('_dependents.isEmpty'): الـ TextEditingController كان ينحذف والحوار
  // لسا بيختفي (الحقل لسا مبني ومربوط فيه).
  for (final viaKeyboard in [false, true]) {
    testWidgets('عدد أيام مخصّص بدون خطأ (${viaKeyboard ? 'Enter' : 'حفظ'})', (t) async {
      await phone(t);
      final dark = ValueNotifier(true);
      await t.pumpWidget(_app(AppLang.ar, const KhatmaHomeScreen(), dark: dark));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('khatma-add')));
      await t.pumpAndSettle();
      for (final n in ['45', '7', '120']) {
        await t.tap(find.byKey(const Key('khatma-days-custom')));
        await t.pumpAndSettle();
        await t.enterText(find.byKey(const Key('khatma-days-field')), n);
        if (viaKeyboard) {
          await t.testTextInput.receiveAction(TextInputAction.done);
        } else {
          await t.tap(find.byKey(const Key('khatma-days-ok')));
        }
        // إطار إطار خلال حركة إغلاق الحوار (هون كان الخطأ).
        for (var i = 0; i < 30; i++) {
          await t.pump(const Duration(milliseconds: 16));
        }
        await t.pumpAndSettle();
        expect(find.byKey(const Key('khatma-days-field')), findsNothing);
      }
      expect(find.byKey(const Key('khatma-days-custom')), findsOneWidget);
      // الحقل المحذوف بدري كان يخرّب شجرة الواجهة، فيطلع بعدها خطأ ثاني عند
      // تغيير الداكن/الفاتح ("really is our descendant"). نبدّل ونتأكد.
      for (final d in [false, true, false]) {
        dark.value = d;
        await t.pumpAndSettle();
      }
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('التفاصيل: ورد اليوم، إنجاز، فائت، تراجع', (t) async {
    await phone(t);
    repo.list.value = KhatmaList([seeded()]);
    await t.pumpWidget(_app(AppLang.en, const KhatmaDetailScreen(id: 'k1')));
    await t.pumpAndSettle();
    expect(find.text('3 days missed'), findsOneWidget);
    expect(find.byKey(const Key('khatma-today')), findsOneWidget);

    await t.tap(find.byKey(const Key('khatma-today-done')));
    await t.pumpAndSettle();
    expect(repo.list.value.byId('k1')!.doneDays, {1});
    expect(find.text('2 days missed'), findsOneWidget);

    await t.tap(find.byKey(const Key('khatma-check-1')));
    await t.pumpAndSettle();
    expect(repo.list.value.byId('k1')!.doneDays, isEmpty);
    expect(find.text('3 days missed'), findsOneWidget);
  });

  testWidgets('إتمام كل الأيام ينقل الختمة للمكتملة مع تاريخ البدء والانتهاء', (t) async {
    await phone(t);
    repo.list.value = KhatmaList([seeded(done: {for (var d = 1; d <= 9; d++) d}, startAgo: 9)]);
    await t.pumpWidget(_app(AppLang.en, const KhatmaDetailScreen(id: 'k1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('khatma-today-done')));
    await t.pumpAndSettle();
    final k = repo.list.value.byId('k1')!;
    expect(k.finished, isTrue);
    expect(find.text('You completed the Khatma. May Allah accept it from you.'), findsOneWidget);
    expect(find.byKey(const Key('khatma-today')), findsNothing);
  });

  testWidgets('صفحة الختمات تعرض المكتملة مع تاريخ البدء', (t) async {
    await phone(t);
    final done = seeded(id: 'old', name: 'Old', finished: DateTime.now(), done: {for (var d = 1; d <= 10; d++) d});
    store.saved = KhatmaList([done]); // الصفحة تحمّل من المخزن عند فتحها
    await t.pumpWidget(_app(AppLang.en, const KhatmaHomeScreen()));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('khatma-empty')), findsOneWidget); // لا جارية
    await _reveal(t, find.byKey(const Key('khatma-card-old')));
    expect(find.byKey(const Key('khatma-card-old')), findsOneWidget);
    expect(find.textContaining('Started on'), findsOneWidget);
    expect(find.textContaining('Finished on'), findsOneWidget);
  });

  testWidgets('حذف ختمة بعد التأكيد', (t) async {
    await phone(t);
    repo.list.value = KhatmaList([seeded()]);
    await t.pumpWidget(_app(AppLang.en, const KhatmaDetailScreen(id: 'k1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('khatma-delete')));
    await t.pumpAndSettle();
    expect(find.text('Delete this Khatma permanently? This cannot be undone.'), findsOneWidget);
    await t.tap(find.byKey(const Key('khatma-delete-yes')));
    await t.pumpAndSettle();
    expect(repo.list.value.items, isEmpty);
  });

  testWidgets('الواجهة بالماليزية والإندونيسية لا تعرض مفاتيح خام', (t) async {
    await phone(t);
    for (final lang in [AppLang.ms, AppLang.id]) {
      repo.list.value = KhatmaList([seeded()]);
      await t.pumpWidget(_app(lang, const KhatmaDetailScreen(id: 'k1')));
      await t.pumpAndSettle();
      expect(find.textContaining('khatma.'), findsNothing);
      expect(find.byKey(const Key('khatma-today')), findsOneWidget);
    }
  });
}
