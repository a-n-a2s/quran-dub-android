// TEMP-DIAG
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_dub/mushaf/mushaf_data.dart';
import 'package:quran_dub/screens/mushaf/mushaf_fit.dart';
import 'package:quran_dub/screens/mushaf/mushaf_page_view.dart';

Future<void> _font(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final p in paths) {
    final bytes = File(p).readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  }
  await loader.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('DIAG fit pages with real font', () async {
    await _font('KFGQPC Hafs', ['assets/fonts/KFGQPC_HafsUthmanic_v18.ttf']);
    final idx = MushafIndex.fromSeedFile('assets/quran/quran_data.json.gz');
    for (final vp in [const Size(388, 815), const Size(388, 790), const Size(388, 840)]) {
      final b = MushafPageView.fitBox(vp.width, vp.height);
      for (final page in [2, 41, 42, 43, 44, 45, 46, 47, 48, 39, 40, 603, 604, 602, 601]) {
        // ignore: avoid_print
        print('DIAG page $page vp=$vp');
        final s = MushafFit.sizeFor(idx, page, b.w, b.h);
        // ignore: avoid_print
        print('DIAG => page $page size=$s');
      }
    }
  }, timeout: const Timeout(Duration(minutes: 3)));
}
