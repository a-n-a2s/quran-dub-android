import 'dart:async';
// لقطات للواجهة الجديدة (للمراجعة البصرية، مش مقارنة golden): بترسم الشاشات
// بالخطوط الحقيقية وبتحفظها PNG بـ build/ui_preview (بترتفع كـ artifact بالـ CI).
// الهدف: نشوف الشكل بدون جهاز. الاختبار بينجح طالما الرسم ما فيه أخطاء.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_dub/adhkar/adhkar_data.dart';
import 'package:quran_dub/l10n/strings.dart';
import 'package:quran_dub/overlay/overlay_translation.dart';
import 'package:quran_dub/translations/translation_repository.dart';
import 'package:quran_dub/ui/language_picker.dart';
import 'package:quran_dub/editor/waveform.dart';
import 'package:quran_dub/mushaf/mushaf_bookmarks.dart';
import 'package:quran_dub/mushaf/mushaf_data.dart';
import 'package:quran_dub/mushaf/mushaf_repository.dart';
import 'package:quran_dub/overlay/overlay_frame.dart';
import 'package:quran_dub/overlay/overlay_layout.dart';
import 'package:quran_dub/overlay/overlay_style.dart';
import 'package:quran_dub/overlay/overlay_timeline.dart';
import 'package:quran_dub/pipeline/recitation_segment.dart';
import 'package:quran_dub/profile/user_profile.dart';
import 'package:quran_dub/projects/recent_projects.dart';
import 'package:quran_dub/screens/about_developer_screen.dart';
import 'package:quran_dub/screens/sources_screen.dart';
import 'package:quran_dub/editor/media_tracks.dart';
import 'package:quran_dub/screens/adhkar_screen.dart';
import 'package:quran_dub/screens/home_screen.dart';
import 'package:quran_dub/screens/auto_transcribe_screen.dart';
import 'package:quran_dub/minutes/export_minutes.dart';
import 'package:quran_dub/screens/mushaf/ayah_actions_sheet.dart';
import 'package:quran_dub/screens/mushaf/mushaf_home_page.dart';
import 'package:quran_dub/screens/mushaf/mushaf_reader_screen.dart';
import 'package:quran_dub/screens/mushaf/mushaf_page_view.dart';
import 'package:quran_dub/screens/onboarding_screen.dart';
import 'package:quran_dub/screens/widgets/editor_timeline.dart';
import 'package:quran_dub/ui/age_ruler.dart';
import 'package:quran_dub/ui/app_settings.dart';
import 'package:quran_dub/names/names_data.dart';
import 'package:quran_dub/screens/names_screen.dart';
import 'package:quran_dub/duas/duas_data.dart';
import 'package:quran_dub/screens/duas_screen.dart';
import 'package:quran_dub/ui/app_theme.dart';
import 'package:quran_dub/ui/theme_reveal.dart';
import 'package:quran_dub/ui/ayah_widgets.dart';
import 'package:quran_dub/pipeline/project_input.dart';
import 'package:quran_dub/screens/overlay_editor_screen.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

Future<void> _font(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final p in paths) {
    final bytes = File(p).readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  }
  await loader.load();
}

String? _materialIcons() {
  final c = <String>[];
  final env = Platform.environment['FLUTTER_ROOT'];
  if (env != null) c.add('$env/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  var dir = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 8; i++) {
    c.add('${dir.path}/material_fonts/MaterialIcons-Regular.otf');
    c.add('${dir.path}/artifacts/material_fonts/MaterialIcons-Regular.otf');
    c.add('${dir.path}/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    dir = dir.parent;
  }
  for (final p in c) {
    if (File(p).existsSync()) return p;
  }
  return null;
}

final _key = GlobalKey();

Future<void> _shot(WidgetTester t, String name) async {
  final ro = _key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final bytes = await t.runAsync(() async {
    final img = await ro.toImage(pixelRatio: 2);
    final d = await img.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    return d!.buffer.asUint8List();
  });
  final dir = Directory('build/ui_preview')..createSync(recursive: true);
  File('${dir.path}/$name.png').writeAsBytesSync(bytes!);
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await t.pump(const Duration(milliseconds: 50));
  }
}

/// مثل [_app] لكن بإعداد التطبيق الحقيقي كاملًا (main.dart): الثيم من
/// [AppSettings.dark] وتبديله يمرّ بـ [ThemeReveal] (دائرة تكشف الثيم الجديد).
Widget _realApp(Widget home) => ValueListenableBuilder<bool>(
      valueListenable: AppSettings.dark,
      builder: (_, dark, __) => _app(home, dark: dark, reveal: true),
    );

/// نفس إعداد التطبيق الحقيقي (يوم 12): اللغة من [AppSettings.lang] والاتجاه منها.
Widget _app(Widget home, {bool dark = true, bool reveal = false}) => RepaintBoundary(
      key: _key,
      child: ValueListenableBuilder<AppLang?>(
        valueListenable: AppSettings.lang,
        builder: (_, l, __) {
          final lang = l ?? AppLang.ar;
          AppStrings.current = AppStrings(lang);
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildAyahTheme(dark: dark),
            themeAnimationDuration: reveal ? Duration.zero : kThemeAnimationDuration,
            builder: reveal ? (c, child) => ThemeReveal(child: child!) : null,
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
        },
      ),
    );

/// ملف ترجمة من الأصول مباشرة (بدون rootBundle/compute في الاختبار).
TranslationData _trData(String key) {
  final src = TranslationCatalog.all.firstWhere((s) => s.key == key);
  final j = jsonDecode(utf8.decode(gzip.decode(File(src.asset).readAsBytesSync()))) as Map<String, dynamic>;
  final fn = <int, String>{};
  (j['fn'] as Map).forEach((k, v) => fn[int.parse('$k')] = v as String);
  return TranslationData(src, [for (final t in j['t'] as List) t as String], fn);
}

RecitationSegment _a(int s, int a, double t0, double t1, String text,
        {bool review = false, int part = 1, int parts = 1}) =>
    RecitationSegment(
        start: t0,
        end: t1,
        kind: parts > 1 ? SegmentKind.partialAyah : SegmentKind.fullAyah,
        surah: s,
        ayah: a,
        part: part,
        partCount: parts,
        text: text,
        showAyahNumber: part == parts,
        tafsir: 'قال قرينه من الشياطين: ربنا ما أضللته، ولكن كان في ضلال بعيد عن الحق',
        confidence: review ? 0.4 : 0.95,
        needsReview: review);

void main() {
  setUpAll(() async {
    await _font(kUiFont, [
      for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold'])
        'assets/fonts/ui/IBMPlexSansArabic-$w.ttf'
    ]);
    await _font('Amiri', ['assets/fonts/Amiri-Regular.ttf']);
    await _font('Amiri Quran', ['assets/fonts/AmiriQuran.ttf']);
    await _font('KFGQPC Hafs', ['assets/fonts/KFGQPC_HafsUthmanic_v18.ttf']);
    final icons = _materialIcons();
    if (icons != null) await _font('MaterialIcons', [icons]);
  });

  Future<void> phone(WidgetTester t) async {
    t.view.physicalSize = const Size(412 * 2, 915 * 2);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
  }

  testWidgets('الرئيسية (ليلي، فيها مشاريع)', (t) async {
    await phone(t);
    final dir = await t.runAsync(() => Directory.systemTemp.createTemp('ui_prev'));
    final store = RecentProjectsStore(dir!);
    AppSettings.storeForTest = store;
    await t.runAsync(() async {
      await store.upsert(RecentProject(
        id: 'a',
        videoPath: '/x/a.mp4',
        title: 'سُوْرَةُ البَقَرَةِ',
        subtitle: 'الآيات ٢٥٥–٢٥٧',
        ayahCount: 3,
        durationSeconds: 74,
        width: 1080,
        height: 1920,
        updatedAt: DateTime.now().subtract(const Duration(minutes: 12)),
        wave: [for (var i = 0; i < 48; i++) (0.25 + 0.7 * ((i * 37) % 11) / 10).clamp(0, 1).toDouble()],
      ));
      await store.upsert(RecentProject(
        id: 'b',
        videoPath: '/x/b.mp4',
        title: 'سُوْرَةُ الكَهْفِ',
        subtitle: 'الآيات ١–١٠',
        ayahCount: 10,
        durationSeconds: 182,
        width: 1080,
        height: 1920,
        updatedAt: DateTime.now().subtract(const Duration(days: 2)),
        wave: [for (var i = 0; i < 48; i++) (0.2 + 0.6 * ((i * 13) % 7) / 6).clamp(0, 1).toDouble()],
      ));
    });
    AppSettings.dark.value = true;
    AppSettings.profile.value = UserProfile.create(name: 'أنس', age: 27);
    await t.pumpWidget(_app(const HomeShell()));
    await t.runAsync(() async {
      final ctx = _key.currentContext!;
      await precacheImage(const AssetImage('assets/branding/logo_mark.png'), ctx);
      await precacheImage(const AssetImage('assets/branding/logo_wave.png'), ctx);
    });
    await _settle(t);
    await _shot(t, '01_home_dark');
  });

  testWidgets('الرئيسية (نهاري، فاضية)', (t) async {
    await phone(t);
    final dir = await t.runAsync(() => Directory.systemTemp.createTemp('ui_prev2'));
    AppSettings.storeForTest = RecentProjectsStore(dir!);
    AppSettings.dark.value = false;
    await t.pumpWidget(_app(const HomeShell(), dark: false));
    await t.runAsync(() async {
      final ctx = _key.currentContext!;
      await precacheImage(const AssetImage('assets/branding/logo_mark.png'), ctx);
      await precacheImage(const AssetImage('assets/branding/logo_wave.png'), ctx);
    });
    await _settle(t);
    await _shot(t, '02_home_light_empty');
    AppSettings.dark.value = true;
  });

  testWidgets('المحرر: المعاينة + الخط الزمني + شريط الأدوات (تركيب للمراجعة)', (t) async {
    await phone(t);
    final segs = [
      _a(50, 27, 0.4, 2.9, 'قَالَ قَرِينُهُۥ رَبَّنَا مَآ أَطۡغَيۡتُهُۥ وَلَٰكِن', part: 1, parts: 2),
      _a(50, 27, 2.9, 5.2, 'كَانَ فِي ضَلَٰلِۭ بَعِيدࣲ', part: 2, parts: 2),
      _a(50, 28, 5.6, 9.8, 'قَالَ لَا تَخۡتَصِمُواْ لَدَيَّ وَقَدۡ قَدَّمۡتُ إِلَيۡكُم بِٱلۡوَعِيدِ',
          review: true),
      _a(50, 29, 10.2, 14, 'مَا يُبَدَّلُ ٱلۡقَوۡلُ لَدَيَّ وَمَآ أَنَا۠ بِظَلَّٰمࣲ لِّلۡعَبِيدِ'),
    ];
    final timeline = OverlayTimeline.build(segs, videoDuration: 16);
    final playhead = ValueNotifier<double>(3.4);
    final peaks = WaveformPeaks(
        [for (var i = 0; i < 320; i++) (0.15 + 0.8 * ((i * 29) % 17) / 16) * (i % 40 < 6 ? 0.2 : 1)],
        0.05,
        16);
    Widget tool(IconData i, String l, {Color c = Colors.white}) => SizedBox(
          width: 70,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(i, color: c, size: 26),
            const SizedBox(height: 6),
            Text(l, style: TextStyle(fontFamily: kUiFont, fontSize: 11.5, color: c)),
          ]),
        );
    await t.pumpWidget(_app(
      Scaffold(
        backgroundColor: const Color(0xFF020E0A),
        body: SafeArea(
          child: Column(children: [
            SizedBox(
              height: 54,
              child: Row(children: [
                const SizedBox(width: 8),
                const Icon(Icons.close_rounded, color: Colors.white, size: 28),
                const Spacer(),
                const Text('1080P', style: TextStyle(color: Colors.white70, fontFamily: kUiFont)),
                const SizedBox(width: 10),
                GoldButton(label: 'تصدير', icon: Icons.file_upload_outlined, height: 38, fontSize: 15, expand: false, onPressed: () {}),
                const SizedBox(width: 12),
              ]),
            ),
            Expanded(
              child: Container(
                color: Colors.black,
                alignment: Alignment.center,
                child: FittedBox(
                  child: Container(
                    width: 1080,
                    height: 1920,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFF3A5A78), Color(0xFF9B7B5C), Color(0xFF2B2B2B)],
                      ),
                    ),
                    child: AyahOverlayFrame(
                      videoWidth: 1080,
                      videoHeight: 1920,
                      cue: timeline.cueAt(3.4),
                      style: const OverlayStyle(shadowStrength: 0.7),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 52,
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Row(children: [
                  const SizedBox(width: 12),
                  const Text('00:03 / 00:16', style: TextStyle(color: Colors.white, fontFamily: kUiFont)),
                  const Spacer(),
                  const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 34),
                  const Spacer(),
                  const Icon(Icons.undo_rounded, color: Colors.white),
                  const SizedBox(width: 16),
                  const Icon(Icons.redo_rounded, color: Colors.white24),
                  const SizedBox(width: 12),
                ]),
              ),
            ),
            Container(
              color: const Color(0xFF071A13),
              padding: const EdgeInsets.only(top: 6),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: EditorTimeline(
                  segments: segs,
                  duration: 16,
                  peaks: peaks,
                  thumbs: const [],
                  playhead: playhead,
                  selectedIndex: 1,
                  onScrubStart: () {},
                  onScrub: (_) {},
                  onScrubEnd: () {},
                  onSelect: (_) {},
                  onHandleStart: (_, __) {},
                  onDragHandle: (_, __, ___) {},
                  onHandleEnd: () {},
                  onAdd: () {},
                ),
              ),
            ),
            Container(
              height: 78,
              color: const Color(0xFF020E0A),
              child: ListView(scrollDirection: Axis.horizontal, children: [
                tool(Icons.chevron_right_rounded, 'رجوع', c: Colors.white60),
                tool(Icons.swap_horiz_rounded, 'تغيير الآية'),
                tool(Icons.tune_rounded, 'التوقيت'),
                tool(Icons.play_circle_outline_rounded, 'تشغيلها'),
                tool(Icons.text_snippet_outlined, 'نص خاص'),
                tool(Icons.delete_outline_rounded, 'حذف', c: AyahColors.danger),
              ]),
            ),
          ]),
        ),
      ),
    ));
    await _settle(t);
    await _shot(t, '03_editor');
  });

  // ---------------- يوم 11: الترحيب والتسجيل ----------------
  Future<void> precacheLogo(WidgetTester t) => t.runAsync(() async {
        final ctx = _key.currentContext!;
        await precacheImage(const AssetImage('assets/branding/logo_mark.png'), ctx);
        await precacheImage(const AssetImage('assets/branding/logo_word.png'), ctx);
      });

  testWidgets('الترحيب: الشاشة الأولى', (t) async {
    await phone(t);
    await t.pumpWidget(_app(const OnboardingScreen()));
    await precacheLogo(t);
    await _settle(t);
    await t.pump(const Duration(milliseconds: 1500));
    await _settle(t);
    await _shot(t, '04_onboarding_welcome');
  });

  testWidgets('التسجيل: الاسم', (t) async {
    await phone(t);
    await t.pumpWidget(_app(const OnboardingScreen(initialStep: 1)));
    await _settle(t);
    await t.enterText(find.byType(TextField), 'أنس');
    await _settle(t);
    await _shot(t, '05_onboarding_name');
  });

  testWidgets('التسجيل: العمر بالمسطرة (نهاري كمان)', (t) async {
    await phone(t);
    await t.pumpWidget(_app(const OnboardingScreen(initialStep: 2)));
    await _settle(t);
    // سحب المسطرة لعمر تاني (الرقم الكبير بيتحدّث).
    await t.drag(find.byType(AgeRulerPicker), const Offset(-120, 0));
    await t.pump(const Duration(milliseconds: 600));
    await _settle(t);
    await _shot(t, '06_onboarding_age');
    AppSettings.dark.value = false;
    await t.pumpWidget(_app(const OnboardingScreen(initialStep: 2), dark: false));
    await _settle(t);
    await _shot(t, '07_onboarding_age_light');
    AppSettings.dark.value = true;
  });

  testWidgets('التسجيل كامل: الاسم الفاضي مرفوض، وبعدين بيحفظ', (t) async {
    await phone(t);
    UserProfile? saved;
    await t.pumpWidget(_app(OnboardingScreen(initialStep: 1, onDone: (p) => saved = p)));
    await _settle(t);
    await t.tap(find.text('التالي'));
    await _settle(t);
    expect(find.text('اكتب اسمك'), findsOneWidget);
    await t.enterText(find.byType(TextField), ' أنس ');
    await t.tap(find.text('التالي'));
    await t.pump(const Duration(milliseconds: 700));
    await _settle(t);
    // نكبس الزر نفسه (النص جوا طبقة الزر ما بيستقبل الضغط بالاختبار).
    t.widget<GoldButton>(find.widgetWithText(GoldButton, 'انتهينا، لنبدأ')).onPressed!();
    await _settle(t);
    expect(saved?.name, 'أنس');
    expect(saved?.age, kDefaultAge);
  });

  // ---------------- يوم 11: مصحفي ----------------
  MushafIndex? mushaf;
  Future<MushafIndex> loadMushaf(WidgetTester t) async {
    mushaf ??= MushafIndex.fromSeedFile('assets/quran/quran_data.json.gz');
    MushafRepository.instance.indexForTest = mushaf;
    final dir = await t.runAsync(() => Directory.systemTemp.createTemp('mushaf_prev'));
    final store = MushafBookmarkStore(File('${dir!.path}/b.json'));
    await t.runAsync(() => store.save(MushafBookmarks.empty.savePage(293)));
    MushafRepository.instance.storeForTest = store;
    MushafRepository.instance.bookmarks.value = MushafBookmarks.empty.savePage(293);
    return mushaf!;
  }


  // يوم 14 (خطأ من جوال أنس): تبديل الداكن/الفاتح من المصحف ومن الإعدادات كان
  // يطلع شاشة حمرا ("really is our descendant"). نبدّل عدة مرات ونتأكد ما في خطأ.
  Future<void> toggleTheme(WidgetTester t, {int times = 4}) async {
    for (var i = 0; i < times; i++) {
      final before = AppSettings.dark.value;
      await t.tap(find.byType(ThemeModeToggle).first);
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      for (var f = 0; f < 45; f++) {
        await t.pump(const Duration(milliseconds: 16));
      }
      await _settle(t);
      expect(AppSettings.dark.value, !before);
      expect(t.takeException(), isNull);
      expect(find.byKey(const ValueKey('theme-reveal-overlay')), findsNothing);
    }
  }

  testWidgets('تبديل النمط والمصحف مفتوح بلا أخطاء', (t) async {
    await phone(t);
    final idx = await loadMushaf(t);
    AppSettings.dark.value = true;
    addTearDown(() => AppSettings.dark.value = true);
    await t.pumpWidget(_realApp(MushafReaderScreen(index: idx, initialPage: 50)));
    await _settle(t);
    await toggleTheme(t);
    // تقليب صفحة بعد التبديل كمان.
    await t.tap(find.byTooltip('الصفحة السابقة'));
    await t.pump(const Duration(milliseconds: 500));
    await _settle(t);
    await toggleTheme(t, times: 2);
  });

  testWidgets('تبديل النمط من الإعدادات بلا أخطاء', (t) async {
    await phone(t);
    await loadMushaf(t);
    AppSettings.dark.value = true;
    addTearDown(() => AppSettings.dark.value = true);
    AppSettings.profile.value = UserProfile.create(name: 'أنس', age: 27);
    await t.pumpWidget(_realApp(const HomeShell()));
    await _settle(t);
    await t.tap(find.byKey(const ValueKey('nav-3')));
    await _settle(t);
    expect(find.text('الإعدادات'), findsWidgets);
    await toggleTheme(t);
    // ومن المصحف بعد التنقل بين الخانات.
    await t.tap(find.text('مصحفي').last);
    await _settle(t);
    await t.tap(find.byKey(const ValueKey('nav-3')));
    await _settle(t);
    await toggleTheme(t, times: 2);
  });

  testWidgets('مصحفي: الفهرس + تابع القراءة + الشريط السفلي', (t) async {
    await phone(t);
    await loadMushaf(t);
    AppSettings.profile.value = UserProfile.create(name: 'أنس', age: 27);
    await t.pumpWidget(_app(const HomeShell()));
    await _settle(t);
    // "مصحفي" موجودة كمان كخيار بالرئيسية (يوم 12): الكبسة بالشريط السفلي هي الأخيرة.
    await t.tap(find.text('مصحفي').last);
    await _settle(t);
    await _settle(t);
    await _shot(t, '08_mushaf_index');
  });

  testWidgets('الشريط السفلي: الخلفية الذهبية تنزلق بين الخانات، والصفحات تتلاشى', (t) async {
    await phone(t);
    await loadMushaf(t);
    AppSettings.profile.value = UserProfile.create(name: 'أنس', age: 27);
    await t.pumpWidget(_app(const HomeShell()));
    await _settle(t);
    Rect pill() => t.getRect(find.byKey(const ValueKey('nav-pill')));
    expect(pill(), isNotNull);
    // من الرئيسية إلى الإعدادات (عبر زر +)، منتصف الحركة للّقطة.
    await t.tap(find.byKey(const ValueKey('nav-3')));
    await t.pump(const Duration(milliseconds: 16));
    await t.pump(const Duration(milliseconds: 170));
    await _shot(t, '25_nav_pill_moving');
    await _settle(t);
    await _shot(t, '25b_nav_settings');
    expect(find.text('الإعدادات'), findsWidgets);
    // ضغطات متتالية سريعة بلا أخطاء، والانتهاء على الأخيرة.
    await t.tap(find.byKey(const ValueKey('nav-1')));
    await t.pump(const Duration(milliseconds: 90));
    await t.tap(find.byKey(const ValueKey('nav-2')));
    await t.pump(const Duration(milliseconds: 90));
    await t.tap(find.byKey(const ValueKey('nav-0')));
    await _settle(t);
    expect(find.byKey(const ValueKey('home-divider-1')), findsOneWidget);
  });

  testWidgets('مصحفي: البحث', (t) async {
    await phone(t);
    await loadMushaf(t);
    await t.pumpWidget(_app(const Scaffold(body: SafeArea(child: MushafHomePage(initialQuery: 'الحي القيوم')))));
    await _settle(t);
    await _shot(t, '09_mushaf_search');
  });

  testWidgets('مصحفي: صفحة ٢ (عنوان السورة والبسملة) ليلي', (t) async {
    await phone(t);
    final idx = await loadMushaf(t);
    await t.pumpWidget(_app(MushafReaderScreen(index: idx, initialPage: 2)));
    await _settle(t);
    await _shot(t, '10_mushaf_page2_dark');
  });

  testWidgets('مصحفي: صفحة ٤٢ وآية الكرسي معلّمة (نهاري)', (t) async {
    await phone(t);
    final idx = await loadMushaf(t);
    AppSettings.dark.value = false;
    await t.pumpWidget(_app(MushafReaderScreen(index: idx, initialPage: 42, highlight: (surah: 2, ayah: 255)),
        dark: false));
    await _settle(t);
    await _shot(t, '11_mushaf_page42_light');
    AppSettings.dark.value = true;
  });

  testWidgets('مصحفي: آخر صفحة (٣ سور) + التقليب للصفحة اللي قبل', (t) async {
    await phone(t);
    final idx = await loadMushaf(t);
    await t.pumpWidget(_app(MushafReaderScreen(index: idx, initialPage: 604)));
    await _settle(t);
    await _shot(t, '12_mushaf_page604');
    await t.tap(find.byTooltip('الصفحة السابقة'));
    await t.pump(const Duration(milliseconds: 500));
    await _settle(t);
    expect(find.textContaining('صفحة ٦٠٣'), findsOneWidget);
  });

  Finder pageView(int n) => find.byWidgetPredicate((w) => w is MushafPageView && w.pageNumber == n);
  ScrollPosition pageScroll(WidgetTester t, int n) => t
      .state<ScrollableState>(find.descendant(of: pageView(n), matching: find.byType(Scrollable)).first)
      .position;

  testWidgets('مصحفي: التكبير بالأزرار + السحب للأسفل + العودة للصفحة كاملة', (t) async {
    await phone(t);
    final idx = await loadMushaf(t);
    AppSettings.mushafZoomPortrait.value = 0;
    addTearDown(() => AppSettings.mushafZoomPortrait.value = 0);
    await t.pumpWidget(_app(MushafReaderScreen(index: idx, initialPage: 50)));
    await _settle(t);
    expect(find.text('الصفحة كاملة'), findsOneWidget);
    expect(pageScroll(t, 50).maxScrollExtent, lessThan(2));
    for (var i = 0; i < 3; i++) {
      await t.tap(find.byKey(const ValueKey('mushaf-zoom-in')));
      await t.pump(const Duration(milliseconds: 400));
    }
    await _settle(t);
    expect(AppSettings.mushafZoomPortrait.value, greaterThan(0));
    expect(find.textContaining('٪'), findsOneWidget);
    // الصفحة طالت وتنسحب للأعلى والأسفل.
    final pos = pageScroll(t, 50);
    expect(pos.maxScrollExtent, greaterThan(200));
    await _shot(t, '23_mushaf_zoom_top');
    await t.drag(pageView(50), const Offset(0, -500));
    await _settle(t);
    expect(pageScroll(t, 50).pixels, greaterThan(200));
    await _shot(t, '23b_mushaf_zoom_scrolled');
    // التقليب يبقى أفقيًا بعد التكبير.
    await t.tap(find.byTooltip('الصفحة التالية'));
    await t.pump(const Duration(milliseconds: 500));
    await _settle(t);
    expect(find.textContaining('صفحة ٥١'), findsOneWidget);
    // الضغط على النسبة يعيد الصفحة كاملة.
    await t.tap(find.byKey(const ValueKey('mushaf-zoom-reset')));
    await _settle(t);
    expect(AppSettings.mushafZoomPortrait.value, 0);
    expect(find.text('الصفحة كاملة'), findsOneWidget);
  });

  testWidgets('مصحفي بالعرض: يبدأ مكبّرًا ويُسحب، والتصغير يعيد الصفحة كاملة', (t) async {
    t.view.physicalSize = const Size(915 * 2, 412 * 2);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final idx = await loadMushaf(t);
    AppSettings.mushafZoomLandscape.value = AppSettings.kMushafLandscapeDefault;
    addTearDown(() => AppSettings.mushafZoomLandscape.value = AppSettings.kMushafLandscapeDefault);
    await t.pumpWidget(_app(MushafReaderScreen(index: idx, initialPage: 50)));
    await _settle(t);
    expect(find.textContaining('٪'), findsOneWidget);
    expect(pageScroll(t, 50).maxScrollExtent, greaterThan(100));
    await _shot(t, '24_mushaf_landscape');
    for (var i = 0; i < 12 && AppSettings.mushafZoomLandscape.value != 0; i++) {
      await t.tap(find.byKey(const ValueKey('mushaf-zoom-out')));
      await t.pump(const Duration(milliseconds: 400));
    }
    await _settle(t);
    expect(AppSettings.mushafZoomLandscape.value, 0);
    expect(find.text('الصفحة كاملة'), findsOneWidget);
    await _shot(t, '24b_mushaf_landscape_full');
  });

  testWidgets('مصحفي: لوحة الآية (التفسير مفتوح)', (t) async {
    await phone(t);
    final idx = await loadMushaf(t);
    final a = idx.page(42).ayahs.firstWhere((x) => x.ayah == 255);
    await t.pumpWidget(_app(Scaffold(
      body: Align(
        alignment: Alignment.bottomCenter,
        child: Material(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: AyahActionsPanel(
            index: idx,
            ayah: a,
            openTafsir: true,
            tafsirForTest:
                'الله الذي لا يستحق الألوهية والعبودية إلا هو، الحيُّ الذي له جميع معاني الحياة الكاملة كما يليق بجلاله، القائم على كل شيء',
          ),
        ),
      ),
    )));
    await _settle(t);
    await _shot(t, '13_mushaf_ayah_sheet');
  });

  // ---------------- يوم 12: لغات الواجهة والترجمة ----------------
  testWidgets('الرئيسية بالإنجليزي (LTR) فيها الخياران والفواصل', (t) async {
    await phone(t);
    final dir = await t.runAsync(() => Directory.systemTemp.createTemp('ui_prev_en'));
    AppSettings.storeForTest = RecentProjectsStore(dir!);
    AppSettings.profile.value = UserProfile.create(name: 'Anas', age: 27);
    AppSettings.lang.value = AppLang.en;
    addTearDown(() => AppSettings.lang.value = null);
    await t.pumpWidget(_app(const HomeShell()));
    await t.runAsync(() async {
      final ctx = _key.currentContext!;
      await precacheImage(const AssetImage('assets/branding/logo_mark.png'), ctx);
      await precacheImage(const AssetImage('assets/branding/logo_wave.png'), ctx);
    });
    await _settle(t);
    expect(find.text('Automatic transcription of Quran verses'), findsOneWidget);
    expect(find.text('Morning & Evening Adhkar'), findsOneWidget);
    expect(find.text('Recent Quran projects'), findsNothing);
    expect(find.byKey(const ValueKey('home-mushaf-card')), findsOneWidget);
    expect(find.byKey(const ValueKey('home-divider-1')), findsOneWidget);
    expect(Directionality.of(t.element(find.text('Home'))), TextDirection.ltr);
    // يوم 14: "النسخ التلقائي" زر تحت "مصحفي" مباشرة يفتح صفحته (الرفع والتصوير هناك).
    final mushaf = t.getRect(find.byKey(const ValueKey('home-mushaf-card')));
    final auto = t.getRect(find.byKey(const ValueKey('home-auto-card')));
    expect(auto.top, greaterThan(mushaf.bottom));
    expect(auto.top - mushaf.bottom, lessThan(30));
    expect(find.text('Upload a file'), findsNothing);
    await _shot(t, '14_home_en_ltr');
    // تحت: الفاصل الثاني وبطاقة الأدعية.
    final home = find.descendant(of: find.byType(CustomScrollView).first, matching: find.byType(Scrollable)).first;
    await t.scrollUntilVisible(find.byKey(const ValueKey('home-divider-2')), 200, scrollable: home);
    expect(find.byKey(const ValueKey('home-divider-2')), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const ValueKey('home-duas-card')), 120, scrollable: home);
    await _settle(t);
    expect(find.byKey(const ValueKey('home-duas-card')), findsOneWidget);
    await _shot(t, '14b_home_en_bottom');
  });

  testWidgets('الرئيسية: أسماء الله الحسنى ودليل الصلاة مربّعان جنب بعض (يوم 14)', (t) async {
    await phone(t);
    final dir = await t.runAsync(() => Directory.systemTemp.createTemp('ui_prev_tiles'));
    AppSettings.storeForTest = RecentProjectsStore(dir!);
    AppSettings.profile.value = UserProfile.create(name: 'أنس', age: 27);
    for (final lang in [AppLang.ar, AppLang.en]) {
      AppSettings.lang.value = lang;
      await t.pumpWidget(_app(HomeShell(key: ValueKey(lang))));
      await _settle(t);
      await t.scrollUntilVisible(find.byKey(const ValueKey('home-names-guide-row')), 400,
          scrollable: find.byType(Scrollable).first);
      await t.drag(find.byType(CustomScrollView).first, const Offset(0, -250));
      await _settle(t);
      final names = t.getRect(find.byKey(const Key('home-names-card')));
      final guide = t.getRect(find.byKey(const Key('home-guide-card')));
      // جنب بعض بنفس الصف، بنفس الحجم، وبينهم مسافة واضحة.
      expect((names.top - guide.top).abs(), lessThan(1));
      expect((names.width - guide.width).abs(), lessThan(1));
      expect((names.height - guide.height).abs(), lessThan(1));
      expect((names.center.dx - guide.center.dx).abs(), greaterThan(names.width + 10));
      // العربي: الأسماء على اليمين (أول الصف)؛ الإنجليزي: على الشمال.
      expect(names.center.dx > guide.center.dx, lang == AppLang.ar);
      await _shot(t, '30_home_tiles_${lang.code}');
    }
    AppSettings.lang.value = null;
  });

  testWidgets('أسماء الله الحسنى: الشبكة وفتح اسم بالزخرفة المتحركة (يوم 14)', (t) async {
    await phone(t);
    final data = NamesData.parse(File('assets/names/names.json').readAsStringSync());
    for (final dark in [true, false]) {
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(_app(NamesScreen(key: ValueKey(dark), dataForTest: data), dark: dark));
      await _settle(t);
      await _shot(t, '31_names_grid_${dark ? 'dark' : 'light'}');
      await t.tap(find.byKey(const Key('names-tile-2')));
      for (var i = 0; i < 14; i++) {
        await t.pump(const Duration(milliseconds: 30));
      }
      await _shot(t, '31b_names_opening_${dark ? 'dark' : 'light'}');
      for (var i = 0; i < 60; i++) {
        await t.pump(const Duration(milliseconds: 30));
      }
      await _shot(t, '31c_names_open_${dark ? 'dark' : 'light'}');
      expect(t.takeException(), isNull);
    }
  });

  testWidgets('الأدعية: العدّاد الثابت يلحقك لما تنزل (يوم 14)', (t) async {
    await phone(t);
    final data = DuasData.parse(File('assets/duas/duas.json').readAsStringSync());
    final cat = data.categories.firstWhere((c) => c.id == 'sleep');
    await t.pumpWidget(_app(DuaCategoryScreen(category: cat)));
    await _settle(t);
    await t.drag(find.byType(ListView).first, const Offset(0, -700));
    await _settle(t);
    await _shot(t, '32_duas_pinned_counter');
    expect(t.takeException(), isNull);
  });

  testWidgets('الرئيسية: بطاقة الأذكار ← خياران ← أذكار الصباح بعدّاد، وبالعربي والملايو', (t) async {
    await phone(t);
    final dir = await t.runAsync(() => Directory.systemTemp.createTemp('ui_prev_adhkar'));
    AppSettings.storeForTest = RecentProjectsStore(dir!);
    AppSettings.profile.value = UserProfile.create(name: 'Anas', age: 27);
    final raw = await t.runAsync(() => File('assets/adhkar/morning_evening.json').readAsString());
    AdhkarRepository.instance.putForTest(AdhkarRepository.parse(raw!));
    addTearDown(() => AppSettings.lang.value = null);

    for (final lang in [AppLang.en, AppLang.ar, AppLang.ms]) {
      AppSettings.lang.value = lang;
      // تفكيك الشجرة القديمة (فيها شاشة الأذكار مفتوحة من الدورة السابقة).
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpWidget(_app(const HomeShell()));
      await t.runAsync(() async {
        final ctx = _key.currentContext!;
        await precacheImage(const AssetImage('assets/branding/logo_mark.png'), ctx);
        await precacheImage(const AssetImage('assets/branding/logo_wave.png'), ctx);
      });
      await _settle(t);
      final card = find.byKey(const ValueKey('home-adhkar-card'));
      await t.dragUntilVisible(card, find.byType(CustomScrollView).first, const Offset(0, -200));
      await _settle(t);
      await t.tap(card);
      await t.pump(const Duration(milliseconds: 1300));
      expect(find.byKey(const ValueKey('adhkar-chooser')), findsOneWidget);
      expect(find.byKey(const ValueKey('adhkar-morning')), findsOneWidget);
      expect(find.byKey(const ValueKey('adhkar-evening')), findsOneWidget);
      if (lang == AppLang.en) await _shot(t, '26_adhkar_chooser_en');
      await t.tap(find.byKey(const ValueKey('adhkar-morning')));
      await t.pump(const Duration(milliseconds: 600));
      await _settle(t);
      expect(find.byKey(const ValueKey('dhikr-75')), findsOneWidget);
      // الترجمة: الإنجليزية موجودة؛ الملايو غير متوفرة (تنبيه)؛ العربية بلا ترجمة.
      expect(find.byKey(const ValueKey('adhkar-no-translation')),
          lang == AppLang.ms ? findsOneWidget : findsNothing);
      await t.tap(find.byKey(const ValueKey('dhikr-75')));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text(AppStrings(lang).digits('1 / 1')), findsWidgets);
      await _shot(t, '27_adhkar_morning_${lang.code}');
      await t.tap(find.byKey(const ValueKey('adhkar-reset')));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text(AppStrings(lang).digits('0 / 1')), findsWidgets);
    }
  });

  testWidgets('الترحيب: كبسة Language ← لوحة اللغات ← Bahasa Melayu', (t) async {
    await phone(t);
    AppSettings.lang.value = null;
    addTearDown(() => AppSettings.lang.value = null);
    await t.pumpWidget(_app(const OnboardingScreen(animateLanguageButton: false)));
    await precacheLogo(t);
    await _settle(t);
    await t.pump(const Duration(milliseconds: 1500));
    expect(find.byKey(const ValueKey('language-button')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('language-button')));
    await t.pump(const Duration(milliseconds: 600));
    await _settle(t);
    for (final l in AppLang.values) {
      expect(find.text(l.nativeName), findsWidgets);
    }
    await _shot(t, '15_language_sheet');
    await t.tap(find.byKey(const ValueKey('language-ms')));
    await t.pump(const Duration(milliseconds: 700));
    await _settle(t);
    expect(AppSettings.lang.value, AppLang.ms);
    expect(find.text('Selamat datang'), findsOneWidget);
    expect(find.text('Mari mulakan'), findsOneWidget);
    await _shot(t, '16_onboarding_ms');
  });

  testWidgets('الترجمة فوق الفيديو: آية + ترجمة + تفسير مترجم + اسم سورة لاتيني', (t) async {
    await phone(t);
    final en = _trData('english_saheeh'), tf = _trData('english_mokhtasar');
    final seg = _a(2, 255, 0, 9, 'ٱللَّهُ لَآ إِلَٰهَ إِلَّا هُوَ ٱلۡحَيُّ ٱلۡقَيُّومُۚ');
    final timeline = OverlayTimeline.build([seg], videoDuration: 10);
    final layout = const OverlayStyle().layout
        .update(OverlayElement.translation, (p) => p.copyWith(enabled: true))
        .update(OverlayElement.surahRef, (p) => p.copyWith(enabled: true));
    await t.pumpWidget(_app(Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: FittedBox(
          child: Container(
            width: 1080,
            height: 1920,
            color: const Color(0xFF34506A),
            child: AyahOverlayFrame(
              videoWidth: 1080,
              videoHeight: 1920,
              cue: timeline.cueAt(2),
              style: OverlayStyle(
                shadowStrength: 0.7,
                layout: layout,
                translation: const OverlayTranslation(
                    ayah: 'en', tafsir: 'en', tafsirMode: TafsirTranslationMode.both, surahRef: 'en'),
              ),
              translations: OverlayTranslationTexts(
                ayah: {'en': en.texts},
                tafsir: {'en': tf.texts},
                surahNames: const {'en': {2: 'Al-Baqarah'}},
              ),
            ),
          ),
        ),
      ),
    )));
    await _settle(t);
    expect(find.byKey(const ValueKey('overlay-translation')), findsOneWidget);
    expect(find.text('Al-Baqarah • Verse 255'), findsOneWidget);
    await _shot(t, '17_overlay_translation');
  });

  testWidgets('مصحفي: لوحة الآية والترجمة مفتوحة (English)', (t) async {
    await phone(t);
    final idx = await loadMushaf(t);
    TranslationRepository.instance.putForTest(_trData('english_saheeh'));
    TranslationRepository.instance.putForTest(_trData('english_mokhtasar'));
    AppSettings.mushafTranslationLang.value = 'en';
    final a = idx.page(42).ayahs.firstWhere((x) => x.ayah == 255);
    await t.pumpWidget(_app(Scaffold(
      body: Align(
        alignment: Alignment.bottomCenter,
        child: Material(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: AyahActionsPanel(index: idx, ayah: a, openTranslation: true),
        ),
      ),
    )));
    await _settle(t);
    await _settle(t);
    expect(find.byKey(const ValueKey('mushaf-tr-text')), findsOneWidget);
    await _shot(t, '18_mushaf_translation');
  });

  // ---------------- عن صانع التطبيق + عدم قص أي نص ----------------
  /// النصوص المقصوصة على الشاشة الحالية (ما عدا ما يخفيه المستخدم بالتمرير).
  List<String> clipped(WidgetTester t) {
    final out = <String>[];
    for (final p in t.renderObjectList<RenderParagraph>(find.byType(RichText, skipOffstage: false))) {
      final cutLines = p.didExceedMaxLines;
      final cutWidth = !p.softWrap && p.getMaxIntrinsicWidth(double.infinity) > p.size.width + 0.5;
      if (cutLines || cutWidth) out.add(p.text.toPlainText());
    }
    return out;
  }

  for (final lang in AppLang.values) {
    testWidgets('شاشة ضيقة (${lang.name}): لا نص مقصوص في الرئيسية والإعدادات وصفحة صانع التطبيق',
        (t) async {
      t.view.physicalSize = const Size(340 * 2, 720 * 2);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      final dir = await t.runAsync(() => Directory.systemTemp.createTemp('ui_fit'));
      AppSettings.storeForTest = RecentProjectsStore(dir!);
      AppSettings.profile.value = UserProfile.create(name: 'عبد الرحمن', age: 27);
      AppSettings.lang.value = lang;
      addTearDown(() => AppSettings.lang.value = null);

      await t.pumpWidget(_app(const HomeShell()));
      await t.runAsync(() async {
        await precacheImage(const AssetImage('assets/branding/logo_mark.png'), _key.currentContext!);
      });
      await _settle(t);
      expect(clipped(t), isEmpty, reason: 'الرئيسية ${lang.name}');
      await _shot(t, '19_home_narrow_${lang.name}');

      // تبويب "مصحفي" بالشريط السفلي.
      await loadMushaf(t);
      await t.tap(find.byIcon(Icons.menu_book_outlined));
      await _settle(t);
      await _settle(t);
      expect(clipped(t), isEmpty, reason: 'مصحفي ${lang.name}');
      await _shot(t, '22_mushaf_narrow_${lang.name}');

      await t.tap(find.byIcon(Icons.settings_outlined));
      await _settle(t);
      expect(clipped(t), isEmpty, reason: 'الإعدادات ${lang.name}');
      expect(find.byKey(const ValueKey('settings-about')), findsOneWidget);
      expect(find.byType(Switch), findsNothing); // أدوات المطوّر أُزيلت
      await _shot(t, '20_settings_${lang.name}');

      // يوم 13: صفحة المصادر ضمن فحص "لا نص مقصوص".
      await t.pumpWidget(_app(const SourcesScreen()));
      await _settle(t);
      expect(clipped(t), isEmpty, reason: 'المصادر ${lang.name}');

      await t.pumpWidget(_app(const AboutDeveloperScreen()));
      await _settle(t);
      expect(clipped(t), isEmpty, reason: 'صانع التطبيق ${lang.name}');
      expect(find.text(kDeveloperPhone), findsOneWidget);
      expect(find.text(kDeveloperInstagram), findsOneWidget);
      await _shot(t, '21_about_${lang.name}');

      await t.pumpWidget(_app(const OnboardingScreen(animateLanguageButton: false)));
      await precacheLogo(t);
      await _settle(t);
      await t.pump(const Duration(milliseconds: 1500));
      expect(clipped(t), isEmpty, reason: 'الترحيب ${lang.name}');
    });
  }

  // ---------------- يوم 13 ----------------
  for (final lang in AppLang.values) {
    testWidgets('صفحة المصادر (${lang.code})', (t) async {
      await phone(t);
      AppSettings.lang.value = lang;
      AppSettings.dark.value = true;
      await t.pumpWidget(_app(const SourcesScreen()));
      await _settle(t);
      // الترجمات من TranslationCatalog: الاسم والإصدار ظاهران.
      expect(find.textContaining('Saheeh International'), findsWidgets);
      expect(find.textContaining('1.1.2'), findsWidgets);
      expect(find.textContaining('QuranEnc.com'), findsWidgets);
      if (lang == AppLang.ar || lang == AppLang.en) await _shot(t, '40_sources_${lang.code}');
      await t.scrollUntilVisible(find.byKey(const ValueKey('sources-licenses')), 300,
          scrollable: find.byType(Scrollable).first);
      await _settle(t);
      if (lang == AppLang.ar || lang == AppLang.en) await _shot(t, '40b_sources_${lang.code}_end');
      AppSettings.lang.value = AppLang.ar;
    });
  }

  testWidgets('الخط الزمني: مسار الفيديو ومسارا الصوت (يوم 13)', (t) async {
    await phone(t);
    AppSettings.lang.value = AppLang.ar;
    final playhead = ValueNotifier<double>(5.2);
    final peaks = WaveformPeaks([for (var i = 0; i < 400; i++) (0.2 + 0.7 * ((i * 37) % 11) / 10).clamp(0, 1).toDouble()], 0.04, 16);
    Widget tl({MediaTrack? track, int? piece}) => Container(
          color: const Color(0xFF071A13),
          padding: const EdgeInsets.only(top: 6),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: EditorTimeline(
              segments: [
                _a(50, 27, 0.4, 2.6, 'قَالَ قَرِينُهُۥ', part: 1, parts: 2),
                _a(50, 27, 2.6, 4.2, 'كَانَ فِي ضَلَٰلِۭ بَعِيدࣲ', part: 2, parts: 2),
                _a(50, 28, 4.2, 7.5, 'قَالَ لَا تَخۡتَصِمُواْ'),
              ],
              duration: 16,
              peaks: peaks,
              thumbs: const [],
              playhead: playhead,
              selectedIndex: null,
              onScrubStart: () {},
              onScrub: (_) {},
              onScrubEnd: () {},
              onSelect: (_) {},
              onHandleStart: (_, __) {},
              onDragHandle: (_, __, ___) {},
              onHandleEnd: () {},
              onAdd: () {},
              trimStart: 1.0,
              trimEnd: 14,
              originalPieces: const [(0.0, 16.0)],
              recitationPieces: const [(0.0, 5.0), (6.5, 16.0)],
              originalMuted: true,
              selectedTrack: track,
              selectedPiece: piece,
              onSelectTrack: (_, __) {},
            ),
          ),
        );
    await t.pumpWidget(_app(Scaffold(
      backgroundColor: const Color(0xFF020E0A),
      body: SafeArea(child: Column(children: [const SizedBox(height: 40), tl(track: MediaTrack.recitation, piece: 1), const SizedBox(height: 30), tl(track: MediaTrack.video, piece: 0)])),
    )));
    await _settle(t);
    await _shot(t, '41_timeline_tracks');
  });

  // يوم 14: المحرر الحقيقي (مش تركيب) بمشغّل فيديو وهمي، بالأربع لغات:
  // تبويب العناصر بخيارات الترجمة، ولوحة دقة التصدير.
  for (final lang in AppLang.values) {
    testWidgets('المحرر الحقيقي (${lang.code}): تبويب العناصر بالترجمة ودقة التصدير', (t) async {
      await phone(t);
      VideoPlayerPlatform.instance = _FakeVideoPlatform();
      AppSettings.lang.value = lang;
      final segs = [
        _a(50, 27, 0.4, 2.9, 'قَالَ قَرِينُهُۥ رَبَّنَا مَآ أَطۡغَيۡتُهُۥ وَلَٰكِن', part: 1, parts: 2),
        _a(50, 27, 2.9, 5.2, 'كَانَ فِي ضَلَٰلِۭ بَعِيدࣲ', part: 2, parts: 2),
        _a(50, 28, 5.6, 9.8, 'قَالَ لَا تَخۡتَصِمُواْ لَدَيَّ وَقَدۡ قَدَّمۡتُ إِلَيۡكُم بِٱلۡوَعِيدِ'),
      ];
      await t.pumpWidget(_app(OverlayEditorScreen(
        input: const ProjectInput(
          videoPath: '/nonexistent/preview.mp4',
          source: VideoSource.gallery,
          videoInfo: VideoInfo(
              width: 1080, height: 1920, rotationDegrees: 0, durationMs: 16000, fps: 30, hasAudioTrack: true),
        ),
        segments: segs,
      )));
      await _settle(t);
      await _shot(t, '42_editor_${lang.code}');

      // تبويب العناصر، وتشغيل ترجمة الآية (تظهر أزرار اللغات وخيار التقسيم).
      final elements = find.text(AppStrings(lang).t('tool.elements'));
      expect(elements, findsWidgets);
      await t.tap(elements.first);
      await _settle(t);
      final sw = find.byKey(const ValueKey('tr-switch-ayah'));
      await t.ensureVisible(sw);
      await t.tap(sw);
      await _settle(t);
      expect(find.byKey(const ValueKey('tr-lang-en')), findsOneWidget);
      // مفتاح ترجمة الآية أول اللوحة: أزرار اللغات وخيار التقسيم تحته.
      Scrollable.ensureVisible(t.element(sw), alignment: 0.0);
      await _settle(t);
      await _shot(t, '43_elements_translation_${lang.code}');
      expect(t.takeException(), isNull);

      // لوحة دقة التصدير (زر بجانب "تصدير").
      await t.tap(find.byIcon(Icons.check_rounded).first);
      await _settle(t);
      await t.tap(find.byKey(const ValueKey('ed.quality')));
      await _settle(t);
      expect(find.text('4K'), findsOneWidget);
      await _shot(t, '44_export_quality_${lang.code}');
      expect(t.takeException(), isNull);

      await t.pumpWidget(const SizedBox());
      await _settle(t);
      AppSettings.lang.value = AppLang.ar;
    });
  }

  testWidgets('يوم 14: صفحة النسخ التلقائي (زر تحت مصحفي، أزرار، دقائق، اشتراكات، مجانية)', (t) async {
    await phone(t);
    final dir = await t.runAsync(() => Directory.systemTemp.createTemp('ui_prev_auto'));
    AppSettings.storeForTest = RecentProjectsStore(dir!);
    AppSettings.profile.value = UserProfile.create(name: 'أنس', age: 27);
    final store = ExportMinutesStore(File('${dir.path}/m.json'));
    await t.runAsync(() => store.record('e1', 3 * 60 + 2));
    AppSettings.minutesStoreForTest = store;
    addTearDown(() => AppSettings.minutesStoreForTest = null);
    // هذا الاختبار عن محتوى صفحة النسخ التلقائي نفسها، مش عن بوابة الكود
    // (لها اختبار مستقل أدناه)، فنفترض جهازًا مفتوحًا مسبقًا.
    AppSettings.autoUnlocked.value = true;
    addTearDown(() => AppSettings.autoUnlocked.value = false);
    for (final lang in [AppLang.ar, AppLang.en]) {
      AppSettings.lang.value = lang;
      await t.pumpWidget(_app(HomeShell(key: ValueKey(lang))));
      await t.runAsync(() => AppSettings.minutes());
      await _settle(t);
      // الشريحة بوحداتها.
      final chip = lang == AppLang.ar
          ? 'دقائق التصدير: ٣ دقائق وثانيتان من ٢٠ دقيقة'
          : 'Export minutes: 3 minutes 2 seconds of 20 minutes';
      expect(find.text(chip), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('home-auto-card')));
      await _settle(t);
      expect(find.byType(AutoTranscribeScreen), findsOneWidget);
      // الترتيب: الأزرار ثم الدقائق ثم الاشتراكات ثم المجانية.
      await _shot(t, '33_auto_top_${lang.code}');
      final up = t.getRect(find.byKey(const Key('auto-upload')));
      final rec = t.getRect(find.byKey(const Key('auto-record')));
      final mins = t.getRect(find.byKey(const Key('auto-minutes')));
      expect(rec.top, greaterThan(up.bottom));
      expect(mins.top, greaterThan(rec.bottom));
      final left = lang == AppLang.ar ? '١٦ دقيقة و٥٨ ثانية' : '16 minutes 58 seconds';
      expect(find.descendant(of: find.byKey(const Key('auto-left')), matching: find.text(left)), findsOneWidget);
      expect(t.takeException(), isNull);
      await _shot(t, '33_auto_top_${lang.code}');
      await t.scrollUntilVisible(find.byKey(const Key('auto-subscribe-0')), 300,
          scrollable: find.byType(Scrollable).last);
      await _settle(t);
      // الاشتراكات بعد الدقائق (الدقائق صعدت فوق).
      expect(find.byKey(const Key('auto-plan-2')), findsOneWidget);
      await _shot(t, '33b_auto_plans_${lang.code}');
      // زر الاشتراك: "قريبًا" فقط، بلا أي دفع.
      await t.tap(find.byKey(const Key('auto-subscribe-0')));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text(lang == AppLang.ar ? 'الاشتراك عبر Google Play قريبًا.' : 'Subscriptions through Google Play are coming soon.'),
          findsOneWidget);
      await t.scrollUntilVisible(find.byKey(const Key('auto-free-usage')), 300,
          scrollable: find.byType(Scrollable).last);
      await _settle(t);
      expect(t.getRect(find.byKey(const Key('auto-free'))).top,
          greaterThan(t.getRect(find.byKey(const Key('auto-topup'))).bottom));
      expect(t.takeException(), isNull);
      await _shot(t, '33c_auto_free_${lang.code}');
      await t.pumpWidget(const SizedBox());
    }
    AppSettings.lang.value = null;
  });
}

/// مشغّل فيديو وهمي: "يجهز" فورًا بمدة 16 ثانية، والعرض تدرّج ألوان.
class _FakeVideoPlatform extends VideoPlayerPlatform {
  int _next = 1;
  final _events = <int, StreamController<VideoEvent>>{};

  @override
  Future<void> init() async {}
  @override
  Future<int?> create(DataSource dataSource) async => _make();
  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async => _make();
  int _make() {
    final id = _next++;
    _events[id] = StreamController<VideoEvent>();
    scheduleMicrotask(() => _events[id]!.add(VideoEvent(
        eventType: VideoEventType.initialized,
        duration: const Duration(seconds: 16),
        size: const Size(1080, 1920))));
    return id;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) => _events[playerId]!.stream;
  @override
  Future<void> dispose(int playerId) async => _events.remove(playerId)?.close();
  @override
  Future<void> setLooping(int playerId, bool looping) async {}
  @override
  Future<void> play(int playerId) async {}
  @override
  Future<void> pause(int playerId) async {}
  @override
  Future<void> setVolume(int playerId, double volume) async {}
  @override
  Future<void> seekTo(int playerId, Duration position) async {}
  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}
  @override
  Future<Duration> getPosition(int playerId) async => const Duration(milliseconds: 3400);
  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async {}
  @override
  Widget buildView(int playerId) => _view();
  @override
  Widget buildViewWithOptions(VideoViewOptions options) => _view();
  Widget _view() => const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF3A5A78), Color(0xFF9B7B5C), Color(0xFF2B2B2B)],
          ),
        ),
      );
}
