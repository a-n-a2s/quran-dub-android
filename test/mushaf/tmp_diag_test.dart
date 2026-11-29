// لقطات للواجهة الجديدة (للمراجعة البصرية، مش مقارنة golden): بترسم الشاشات
// بالخطوط الحقيقية وبتحفظها PNG بـ build/ui_preview (بترتفع كـ artifact بالـ CI).
// الهدف: نشوف الشكل بدون جهاز. الاختبار بينجح طالما الرسم ما فيه أخطاء.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_dub/editor/waveform.dart';
import 'package:quran_dub/mushaf/mushaf_bookmarks.dart';
import 'package:quran_dub/mushaf/mushaf_data.dart';
import 'package:quran_dub/mushaf/mushaf_repository.dart';
import 'package:quran_dub/overlay/overlay_frame.dart';
import 'package:quran_dub/overlay/overlay_style.dart';
import 'package:quran_dub/overlay/overlay_timeline.dart';
import 'package:quran_dub/pipeline/recitation_segment.dart';
import 'package:quran_dub/profile/user_profile.dart';
import 'package:quran_dub/projects/recent_projects.dart';

import 'package:quran_dub/screens/mushaf/ayah_actions_sheet.dart';
import 'package:quran_dub/screens/mushaf/mushaf_home_page.dart';
import 'package:quran_dub/screens/mushaf/mushaf_reader_screen.dart';
import 'package:quran_dub/screens/mushaf/mushaf_fit.dart';
import 'package:quran_dub/screens/onboarding_screen.dart';
import 'package:quran_dub/screens/widgets/editor_timeline.dart';
import 'package:quran_dub/ui/app_settings.dart';
import 'package:quran_dub/ui/app_theme.dart';
import 'package:quran_dub/ui/ayah_widgets.dart';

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

Widget _app(Widget home, {bool dark = true}) => RepaintBoundary(
      key: _key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAyahTheme(dark: dark),
        builder: (c, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
        home: home,
      ),
    );


void main() {
  setUpAll(() async {
    await _font(kUiFont, [
      for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold'])
        'assets/fonts/ui/IBMPlexSansArabic-$w.ttf'
    ]);
    await _font('Amiri', ['assets/fonts/Amiri-Regular.ttf']);
    await _font('Amiri Quran', ['assets/fonts/AmiriQuran.ttf']);
    await _font('KFGQPC Hafs', ['assets/fonts/KFGQPC_HafsUthmanic_v18.ttf']);
  });

  testWidgets('DIAG صفحة 42', (t) async {
    t.view.physicalSize = const Size(412 * 2, 915 * 2);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final sw = Stopwatch()..start();
    void log(String m) => debugPrint('DIAG [${sw.elapsedMilliseconds}ms] $m layouts=${MushafFit.dbgLayouts} us=${MushafFit.dbgMicros}');
    final idx = MushafIndex.fromSeedFile('assets/quran/quran_data.json.gz');
    log('index loaded');
    await t.pumpWidget(_app(MushafReaderScreen(index: idx, initialPage: 42, highlight: (surah: 2, ayah: 255))));
    log('pumpWidget done');
    for (var i = 0; i < 6; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      log('runAsync $i');
      await t.pump(const Duration(milliseconds: 50));
      log('pump $i');
    }
  });
}
