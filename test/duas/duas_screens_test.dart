// شاشات الأدعية: خانات تفاعلية، فتح خانة، طيّ وفتح فصل، عدّاد، ولغات الواجهة.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_dub/duas/duas_data.dart';
import 'package:quran_dub/l10n/strings.dart';
import 'package:quran_dub/screens/duas_screen.dart';
import 'package:quran_dub/ui/app_theme.dart';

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

/// ينزل بالقائمة حتى يظهر العنصر (القوائم كسولة)، ثم يثبّت الإطار.
Future<void> _reveal(WidgetTester t, Finder f) async {
  await t.scrollUntilVisible(f, 300, scrollable: find.byType(Scrollable).first, maxScrolls: 300);
  // بنص الشاشة، مش تحت العدّاد الثابت اللي بيظهر فوق لما تنزل (يوم 14).
  await Scrollable.ensureVisible(t.element(f), alignment: 0.5);
  await t.pump();
  await t.pump(const Duration(milliseconds: 300));
}

void main() {
  final data = DuasData.parse(File('assets/duas/duas.json').readAsStringSync());

  Future<void> phone(WidgetTester t) async {
    t.view.physicalSize = const Size(412 * 2, 915 * 2);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
  }

  testWidgets('صفحة الخانات: ١٨ خانة، وفتح خانة وعرض أدعيتها وعدّاد', (t) async {
    await phone(t);
    await t.pumpWidget(_app(AppLang.en, DuasScreen(dataForTest: data)));
    await t.pumpAndSettle();
    for (final c in data.categories) {
      expect(find.byKey(ValueKey('dua-cat-${c.id}')), findsOneWidget, reason: c.id);
    }
    expect(find.text('Supplications'), findsWidgets);
    expect(find.text('Prayer'), findsOneWidget);

    // خانة الاستخارة: فصل واحد مفتوح فيه دعاء واحد.
    final cat = find.byKey(const ValueKey('dua-cat-istikhara'));
    await _reveal(t, cat);
    await t.tap(cat);
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('dua-group-26')), findsOneWidget);
    final first = data.categories.firstWhere((c) => c.id == 'istikhara').groups.first.items.first;
    final card = find.byKey(ValueKey('dua-${first.id}'));
    expect(card, findsOneWidget);
    // مصدر الحديث ظاهر.
    expect(find.byKey(ValueKey('dua-ref-${first.id}')), findsOneWidget);
    expect(find.text('0 / 1'), findsOneWidget);
    final chip = find.byKey(ValueKey('dua-count-${first.id}'));
    await _reveal(t, chip);
    await t.tap(chip);
    await t.pumpAndSettle();
    expect(find.text('0 / 1'), findsNothing);
    expect(find.byIcon(Icons.check_rounded), findsWidgets);
    // التصفير.
    await t.tap(find.byKey(const ValueKey('duas-reset')));
    await t.pumpAndSettle();
    expect(find.text('0 / 1'), findsOneWidget);
  });

  testWidgets('دعاء يتكرر: العدّاد يزيد حتى يكتمل ثم يعود للصفر', (t) async {
    await phone(t);
    final cat = data.categories.firstWhere((c) => c.id == 'sleep');
    DuaGroup? group;
    DuaItem? target;
    for (final g in cat.groups) {
      final m = g.items.where((d) => d.repeat > 1);
      if (m.isNotEmpty) {
        group = g;
        target = m.first;
        break;
      }
    }
    expect(target, isNotNull, reason: 'لا دعاء مكرر بخانة النوم');
    await t.pumpWidget(_app(AppLang.ms, DuaCategoryScreen(category: cat)));
    await t.pumpAndSettle();
    if (group!.id != cat.groups.first.id) {
      final header = find.byKey(ValueKey('dua-header-g${group.id}'));
      await _reveal(t, header);
      await t.tap(header);
      await t.pumpAndSettle();
    }
    final chip = find.byKey(ValueKey('dua-count-${target!.id}'));
    await _reveal(t, chip);
    for (var i = 1; i <= target.repeat; i++) {
      await t.tap(chip);
      await t.pump(const Duration(milliseconds: 300));
    }
    expect((t.widget(chip) as Text).data, '${target.repeat} / ${target.repeat}');
    await t.tap(chip);
    await t.pump(const Duration(milliseconds: 300));
    expect((t.widget(chip) as Text).data, '0 / ${target.repeat}');
  });

  testWidgets('يوم 14: عدّاد ثابت يلحقك لما تنزل (مثل أذكار الصباح والمساء)', (t) async {
    await phone(t);
    final cat = data.categories.reduce((a, b) =>
        a.groups.fold<int>(0, (n, g) => n + g.items.length) >= b.groups.fold<int>(0, (n, g) => n + g.items.length)
            ? a
            : b);
    await t.pumpWidget(_app(AppLang.ar, DuaCategoryScreen(category: cat)));
    await t.pumpAndSettle();
    final pinned = find.byKey(const ValueKey('pinned-progress'));
    double opacity() => t.widget<AnimatedOpacity>(find.ancestor(of: pinned, matching: find.byType(AnimatedOpacity))).opacity;
    expect(opacity(), 0);
    // ننزل: العدّاد يظهر فوق.
    await t.drag(find.byType(ListView), const Offset(0, -600));
    await t.pumpAndSettle();
    expect(opacity(), 1);
    final r = t.getRect(pinned);
    expect(r.top, lessThan(120));
    // كبسة على دعاء تحدّث العدّاد الثابت.
    final first = cat.groups.first.items.first;
    final chip = find.byKey(ValueKey('dua-count-${first.id}'));
    await t.drag(find.byType(ListView), const Offset(0, 600));
    await t.pumpAndSettle();
    expect(opacity(), 0);
    await t.tap(chip);
    await t.pumpAndSettle();
    await t.drag(find.byType(ListView), const Offset(0, -600));
    await t.pumpAndSettle();
    final done = first.repeat == 1 ? 1 : 0;
    expect(find.descendant(of: pinned, matching: find.textContaining('$done'.replaceAll('0', '٠').replaceAll('1', '١'))),
        findsWidgets);
    expect(t.takeException(), isNull);
  });

  testWidgets('طيّ الفصل وفتحه، والملايو والعربية بلا أخطاء', (t) async {
    await phone(t);
    final cat = data.categories.firstWhere((c) => c.id == 'travel');
    for (final lang in [AppLang.ar, AppLang.id]) {
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpWidget(_app(lang, DuaCategoryScreen(category: cat)));
      await t.pumpAndSettle();
      final g1 = cat.groups.first;
      final g2 = cat.groups[1];
      // الأول مفتوح، الثاني مطوي.
      expect(find.byKey(ValueKey('dua-${g1.items.first.id}')), findsOneWidget);
      expect(find.byKey(ValueKey('dua-${g2.items.first.id}')), findsNothing);
      final h2 = find.byKey(ValueKey('dua-header-g${g2.id}'));
      await _reveal(t, h2);
      await t.tap(h2);
      await t.pumpAndSettle();
      expect(find.byKey(ValueKey('dua-${g2.items.first.id}')), findsOneWidget);
      await _reveal(t, h2);
      await t.tap(h2);
      await t.pumpAndSettle();
      expect(find.byKey(ValueKey('dua-${g2.items.first.id}')), findsNothing);
    }
  });

  testWidgets('الأدعية القرآنية تظهر بمرجع السورة والآية', (t) async {
    await phone(t);
    final cat = data.categories.firstWhere((c) => c.id == 'jawami');
    await t.pumpWidget(_app(AppLang.en, DuaCategoryScreen(category: cat)));
    await t.pumpAndSettle();
    final quran = find.byKey(const ValueKey('dua-header-quran'));
    await _reveal(t, quran);
    await t.tap(quran);
    await t.pumpAndSettle();
    final q = cat.quranItems.first;
    final ref = find.byKey(ValueKey('dua-quran-ref-${q.id}'));
    await _reveal(t, ref);
    expect(ref, findsOneWidget);
    expect((t.widget(ref) as Text).data, contains('verse'));
  });

  test('نص المشاركة: عربي + ترجمة + مصدر، والقرآني بين قوسين مع المرجع', () {
    final d = data.categories.first.groups.first.items.first;
    final t = duaShareText(d, AppLang.en, sourceLabel: 'Source');
    expect(t, contains(d.ar));
    expect(t, contains(d.translation('en')!));
    expect(t, contains('Source: ${d.reference('en')!}'));
    final ar = duaShareText(d, AppLang.ar, sourceLabel: 'المصدر');
    expect(ar.contains(d.translation('en')!), isFalse);
    final q = data.categories.expand((c) => c.quranItems).first;
    final qt = duaShareText(q, AppLang.ms, sourceLabel: 'Sumber', quranRef: 'Surah X, ayat 1');
    expect(qt, startsWith('﴿'));
    expect(qt, contains('[Surah X, ayat 1]'));
  });
}
