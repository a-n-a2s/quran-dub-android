// يوم 14: لقطة لكل شاشة بالأربع لغات (ar/en/ms/id)، لفحص الاتجاه (RTL/LTR)
// وعدم قصّ أي نص. اللقطات تُحفظ في build/ui_preview/5x_<شاشة>_<لغة>.png
// وترتفع مع باقي اللقطات بالـ CI. الاختبار يفشل لو نص انقصّ أو الرسم فيه خطأ.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_dub/adhkar/adhkar_data.dart';
import 'package:quran_dub/duas/duas_data.dart';
import 'package:quran_dub/editor/media_tracks.dart';
import 'package:quran_dub/editor/waveform.dart';
import 'package:quran_dub/guide/guide_data.dart';
import 'package:quran_dub/khatma/khatma.dart';
import 'package:quran_dub/khatma/khatma_repository.dart';
import 'package:quran_dub/l10n/strings.dart';
import 'package:quran_dub/mushaf/mushaf_bookmarks.dart';
import 'package:quran_dub/mushaf/mushaf_data.dart';
import 'package:quran_dub/mushaf/mushaf_repository.dart';
import 'package:quran_dub/names/names_data.dart';
import 'package:quran_dub/pipeline/recitation_segment.dart';
import 'package:quran_dub/profile/user_profile.dart';
import 'package:quran_dub/projects/recent_projects.dart';
import 'package:quran_dub/screens/about_developer_screen.dart';
import 'package:quran_dub/screens/adhkar_screen.dart';
import 'package:quran_dub/screens/auto_transcribe_screen.dart';
import 'package:quran_dub/screens/duas_screen.dart';
import 'package:quran_dub/screens/guide_screen.dart';
import 'package:quran_dub/screens/home_screen.dart';
import 'package:quran_dub/screens/khatma_screens.dart';
import 'package:quran_dub/screens/names_screen.dart';
import 'package:quran_dub/screens/onboarding_screen.dart';
import 'package:quran_dub/screens/sources_screen.dart';
import 'package:quran_dub/screens/stats_screen.dart';
import 'package:quran_dub/screens/tasbih_screen.dart';
import 'package:quran_dub/screens/widgets/editor_timeline.dart';
import 'package:quran_dub/tasbih/tasbih_model.dart';
import 'package:quran_dub/tasbih/tasbih_repository.dart';
import 'package:quran_dub/ui/app_settings.dart';
import 'package:quran_dub/ui/app_theme.dart';
import 'package:quran_dub/usage/usage_data.dart';
import 'package:quran_dub/usage/usage_tracker.dart';

/// مخازن بالذاكرة: ملفات القرص تعلّق بزمن الاختبار الوهمي.
class _TasbihMem extends TasbihStore {
  _TasbihMem() : super(File('unused.json'));
  @override
  Future<TasbihState> load() async => const TasbihState();
  @override
  Future<void> save(TasbihState s) async {}
}

class _KhatmaMem extends KhatmaStore {
  _KhatmaMem() : super(File('unused.json'));
  @override
  Future<KhatmaList> load() async => KhatmaList.empty;
  @override
  Future<void> save(KhatmaList l) async {}
}

class _UsageMem extends UsageStore {
  _UsageMem() : super(File('unused.json'));
  @override
  Future<UsageData> load() async => UsageData();
  @override
  Future<void> save(UsageData d) async {}
}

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
    final img = await ro.toImage(pixelRatio: 1.5);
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

Widget _app(Widget home) => RepaintBoundary(
      key: _key,
      child: ValueListenableBuilder<AppLang?>(
        valueListenable: AppSettings.lang,
        builder: (_, l, __) {
          final lang = l ?? AppLang.ar;
          AppStrings.current = AppStrings(lang);
          return MaterialApp(
            debugShowCheckedModeBanner: false,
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
        },
      ),
    );

/// النصوص المقصوصة على الشاشة الحالية.
List<String> _clipped(WidgetTester t) {
  final out = <String>[];
  for (final p in t.renderObjectList<RenderParagraph>(find.byType(RichText, skipOffstage: false))) {
    final cutLines = p.didExceedMaxLines;
    final cutWidth = !p.softWrap && p.getMaxIntrinsicWidth(double.infinity) > p.size.width + 0.5;
    if (cutLines || cutWidth) out.add(p.text.toPlainText());
  }
  return out;
}

RecitationSegment _a(int s, int a, double t0, double t1, String text, {int part = 1, int parts = 1}) =>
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
        confidence: 0.95);

void main() {
  MushafIndex? mushaf;
  final duas = DuasData.parse(File('assets/duas/duas.json').readAsStringSync());
  final names = NamesData.parse(File('assets/names/names.json').readAsStringSync());
  final guide = GuideData.parse(File('assets/guide/guide.json').readAsStringSync());
  final adhkar = AdhkarRepository.parse(File('assets/adhkar/morning_evening.json').readAsStringSync());

  setUpAll(() async {
    await _font(kUiFont, [
      for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) 'assets/fonts/ui/IBMPlexSansArabic-$w.ttf'
    ]);
    await _font('Amiri', ['assets/fonts/Amiri-Regular.ttf']);
    await _font('Amiri Quran', ['assets/fonts/AmiriQuran.ttf']);
    await _font('KFGQPC Hafs', ['assets/fonts/KFGQPC_HafsUthmanic_v18.ttf']);
    final icons = _materialIcons();
    if (icons != null) await _font('MaterialIcons', [icons]);
  });

  setUp(() {
    UsageTracker.instance.storeForTest = _UsageMem();
    UsageTracker.instance.enabled = false;
    TasbihRepository.instance.storeForTest = _TasbihMem();
    KhatmaRepository.instance.syncRemindersEnabled = false;
    KhatmaRepository.instance.storeForTest = _KhatmaMem();
    KhatmaRepository.instance.list.value = KhatmaList.empty;
    AdhkarRepository.instance.putForTest(adhkar);
    mushaf ??= MushafIndex.fromSeedFile('assets/quran/quran_data.json.gz');
    MushafRepository.instance.indexForTest = mushaf;
    MushafRepository.instance.bookmarks.value = MushafBookmarks.empty.savePage(293);
  });
  tearDown(() {
    UsageTracker.instance.enabled = true;
    AppSettings.lang.value = null;
  });

  Future<void> phone(WidgetTester t) async {
    t.view.physicalSize = const Size(412 * 2, 915 * 2);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
  }

  for (final lang in AppLang.values) {
    final code = lang.code;
    final dir = lang == AppLang.ar ? TextDirection.rtl : TextDirection.ltr;

    testWidgets('كل الشاشات ($code): الاتجاه صحيح ولا نص مقصوص', (t) async {
      await phone(t);
      final tmp = await t.runAsync(() => Directory.systemTemp.createTemp('all_screens'));
      AppSettings.storeForTest = RecentProjectsStore(tmp!);
      AppSettings.profile.value = UserProfile.create(name: 'Anas', age: 27);
      AppSettings.lang.value = lang;
      final bm = MushafBookmarkStore(File('${tmp.path}/b.json'));
      await t.runAsync(() => bm.save(MushafBookmarks.empty.savePage(293)));
      MushafRepository.instance.storeForTest = bm;

      Future<void> check(String name, {bool shot = true}) async {
        await _settle(t);
        expect(_clipped(t), isEmpty, reason: '$name $code');
        // اتجاه الشاشة من اللغة: العربية RTL والباقي LTR.
        final ctx = t.element(find.byType(Scaffold).first);
        expect(Directionality.of(ctx), dir, reason: '$name $code');
        if (shot) await _shot(t, '${name}_$code');
      }

      Future<void> open(Widget w, String name) async {
        await t.pumpWidget(const SizedBox.shrink());
        await t.pumpWidget(_app(w));
        await t.pump(const Duration(milliseconds: 900));
        await check(name);
      }

      // الرئيسية (فيها شريحة الدقائق، يوم 13) ثم أسفلها، ثم مصحفي والإعدادات.
      await t.pumpWidget(_app(const HomeShell()));
      await t.runAsync(() async {
        final ctx = _key.currentContext!;
        await precacheImage(const AssetImage('assets/branding/logo_mark.png'), ctx);
        await precacheImage(const AssetImage('assets/branding/logo_wave.png'), ctx);
      });
      await t.pump(const Duration(milliseconds: 900));
      await check('50_home');
      expect(find.byKey(const ValueKey('home-minutes-chip')), findsOneWidget);
      await t.drag(find.byType(CustomScrollView).first, const Offset(0, -2400));
      await check('50b_home_bottom');
      await t.tap(find.byIcon(Icons.menu_book_outlined));
      await t.pump(const Duration(milliseconds: 900));
      await check('51_mushaf_index');
      await t.tap(find.byIcon(Icons.settings_outlined));
      await t.pump(const Duration(milliseconds: 900));
      await check('52_settings');

      await open(const OnboardingScreen(animateLanguageButton: false), '53_onboarding');
      await open(const AdhkarScreen(kind: AdhkarKind.morning), '54_adhkar_morning');
      await open(DuasScreen(dataForTest: duas), '55_duas');
      await open(NamesScreen(dataForTest: names), '56_names');
      await open(GuideScreen(dataForTest: guide), '57_guide');
      await open(const TasbihScreen(), '58_tasbih');
      await open(const KhatmaHomeScreen(), '59_khatma');
      await open(const StatsScreen(), '60_stats');
      await open(const SourcesScreen(), '61_sources');
      await open(const AboutDeveloperScreen(), '62_about');
      // يوم 14: صفحة النسخ التلقائي (الأزرار، الدقائق، الاشتراكات، المجانية).
      await open(const AutoTranscribeScreen(), '63_auto');
      await t.drag(find.byKey(const Key('auto-list')), const Offset(0, -900));
      await check('63b_auto_plans');
      await t.drag(find.byKey(const Key('auto-list')), const Offset(0, -2400));
      await check('63c_auto_free');

      // يوم 13: الخط الزمني بمساراته (الخط الزمني نفسه LTR دائماً مثل CapCut).
      final playhead = ValueNotifier<double>(5.2);
      final peaks = WaveformPeaks(
          [for (var i = 0; i < 400; i++) (0.2 + 0.7 * ((i * 37) % 11) / 10).clamp(0, 1).toDouble()], 0.04, 16);
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpWidget(_app(Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.only(top: 60),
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
                selectedTrack: MediaTrack.recitation,
                selectedPiece: 1,
                onSelectTrack: (_, __) {},
              ),
            ),
          ),
        ),
      )));
      await _settle(t);
      expect(_clipped(t), isEmpty, reason: 'الخط الزمني $code');
      await _shot(t, '63_timeline_$code');
      await t.pumpWidget(const SizedBox.shrink());
    });
  }
}
