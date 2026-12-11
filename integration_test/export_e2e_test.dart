// تجربة التصدير الحقيقي على محاكي أندرويد (يوم 8، `.github/workflows/export-e2e.yml`).
//
// الـ CI بيولّد مقاطع اختبار (عمودي/أفقي/مربّع/مدوّر/أبعاد فردية/ملف تلاوة
// منفصل) وبيحطها بـ files/e2e_in مع cases.json. لكل حالة: بنفتح ExportScreen
// نفسها (autoStart) → صور النص بـ AyahOverlayFrame → ExportService (Media3) →
// المعرض. بعدين بنقارن إطارات من الناتج مع (إطار الأصل + صورة النص بشفافية
// OverlayTimeline.opacityOf) بنفس اللحظة: لو الحرق بمكانه وبشكله، الفرق صغير.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:quran_dub/asr/native_audio_decoder.dart';
import 'package:quran_dub/asr/wav_audio.dart';
import 'package:quran_dub/editor/segment_edits.dart';
import 'package:quran_dub/export/export_plan.dart';
import 'package:quran_dub/export/export_request.dart';
import 'package:quran_dub/export/export_settings.dart';
import 'package:quran_dub/export/export_status.dart';
import 'package:quran_dub/export/video_tools.dart';
import 'package:quran_dub/overlay/ayah_font.dart';
import 'package:quran_dub/overlay/overlay_colors.dart';
import 'package:quran_dub/overlay/overlay_frame.dart';
import 'package:quran_dub/overlay/overlay_layout.dart';
import 'package:quran_dub/overlay/overlay_style.dart';
import 'package:quran_dub/overlay/overlay_translation.dart';
import 'package:quran_dub/pipeline/project_input.dart';
import 'package:quran_dub/pipeline/quran_text_source.dart';
import 'package:quran_dub/pipeline/recitation_segment.dart';
import 'package:quran_dub/pipeline/segment_factory.dart';
import 'package:quran_dub/platform/video_info.dart';
import 'package:quran_dub/screens/export_screen.dart';
import 'package:quran_dub/translations/translation_repository.dart';

import '../test/export/fixtures.dart';

Future<Uint8List> decodePngRgba(Uint8List png) async {
  final codec = await ui.instantiateImageCodec(png);
  final frame = await codec.getNextFrame();
  final d = await frame.image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
  frame.image.dispose();
  return d!.buffer.asUint8List();
}

Future<Uint8List> encodePng(Uint8List rgba, int w, int h) async {
  final c = Completer<ui.Image>();
  ui.decodeImageFromPixels(rgba, w, h, ui.PixelFormat.rgba8888, c.complete);
  final img = await c.future;
  final d = await img.toByteData(format: ui.ImageByteFormat.png);
  img.dispose();
  return d!.buffer.asUint8List();
}

/// تصغير بالعيّنة (للصور المرفقة بالتقرير).
Uint8List shrink(Uint8List rgba, int w, int h, int f) {
  final sw = w ~/ f, sh = h ~/ f;
  final out = Uint8List(sw * sh * 4);
  for (var y = 0; y < sh; y++) {
    for (var x = 0; x < sw; x++) {
      final s = ((y * f) * w + x * f) * 4, d = (y * sw + x) * 4;
      out[d] = rgba[s];
      out[d + 1] = rgba[s + 1];
      out[d + 2] = rgba[s + 2];
      out[d + 3] = 255;
    }
  }
  return out;
}

class FrameCheck {
  final double t;
  final double alpha;
  final double maeText; // ناتج مقابل المتوقع (الأصل + النص) بمكان الحروف
  final double maeTextVsSource; // ناتج مقابل الأصل بمكان الحروف (لازم كبير: النص ظاهر)
  final double maeOutside; // برا الشريط: ناتج مقابل الأصل (لازم صغير)
  final int expectedFirstRow;
  final int outFirstRow;

  /// يوم 9 (0ب): قياس الظل وحده (بكسلات بلون عكس النص، شفافيتها بين 8% و97%).
  /// shadowExpDiff = متوسط |المتوقع − الأصل|، shadowOutDiff = متوسط |الناتج − الأصل|،
  /// shadowMae = متوسط |الناتج − المتوقع|. لو الظل اختفى بالتصدير: shadowOutDiff ≈ 0.
  int shadowN = 0;
  double shadowExpDiff = 0, shadowOutDiff = 0, shadowMae = 0;
  FrameCheck(this.t, this.alpha, this.maeText, this.maeTextVsSource,
      this.maeOutside, this.expectedFirstRow, this.outFirstRow);
  Map<String, Object?> toJson() => {
        't': t,
        'alpha': alpha,
        'maeText': maeText,
        'maeTextVsSource': maeTextVsSource,
        'maeOutside': maeOutside,
        'expectedFirstRow': expectedFirstRow,
        'outFirstRow': outFirstRow,
        'shadowN': shadowN,
        'shadowExpDiff': shadowExpDiff,
        'shadowOutDiff': shadowOutDiff,
        'shadowMae': shadowMae,
      };
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // ExportScreen/OverlayRenderHost بيستنوا إطارات حقيقية (endOfFrame).
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('تصدير حقيقي: الأبعاد، الصوت، ومكان وشكل النص المحروق', (tester) async {
    final support = await getApplicationSupportDirectory();
    final inDir = Directory('${support.path}/e2e_in');
    final outDir = Directory('${support.path}/e2e_out')..createSync(recursive: true);
    // الـ CI بيحط المقاطع بعد ما ينزل التطبيق.
    for (var i = 0; i < 900 && !File('${inDir.path}/READY').existsSync(); i++) {
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    expect(File('${inDir.path}/READY').existsSync(), isTrue,
        reason: 'ما وصلت مقاطع الاختبار');
    final cases = (jsonDecode(File('${inDir.path}/cases.json').readAsStringSync())
            as List)
        .cast<Map<String, dynamic>>();

    final summary = <Map<String, Object?>>[];
    var allOk = true;
    for (final c in cases) {
      final r = await _runCase(tester, c, inDir.path, outDir.path);
      summary.add(r);
      if (r['ok'] != true) allOk = false;
      // ignore: avoid_print
      print('E2E_CASE ${jsonEncode(r)}');
    }
    File('${outDir.path}/summary.json').writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert(summary));
    // ignore: avoid_print
    print('E2E_SUMMARY ${jsonEncode(summary)}');
    // الـ CI بيسحب e2e_out قبل ما flutter test يشيل التطبيق.
    File('${outDir.path}/DONE_WRITING').writeAsStringSync('1');
    for (var i = 0; i < 180 && !File('${outDir.path}/PULLED').existsSync(); i++) {
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    expect(allOk, isTrue, reason: const JsonEncoder.withIndent(' ').convert(summary));
  }, timeout: const Timeout(Duration(minutes: 45)));
}

/// عدد كتل النص بصورة أول مقطع لكل حالة (يوم 14، لمقارنة حالة الترجمة).
final _blocksByCase = <String, int>{};

Future<Map<String, Object?>> _runCase(WidgetTester tester, Map<String, dynamic> c,
    String inDir, String outDir) async {
  final name = c['name'] as String;
  final problems = <String>[];
  final result = <String, Object?>{'name': name};
  try {
    final videoPath = '$inDir/${c['file']}';
    final info = await VideoInfoReader.read(videoPath);
    result['source'] = info.toString();
    var input = ProjectInput(
        videoPath: videoPath, source: VideoSource.gallery, videoInfo: info);
    if (c['audio'] != null) input = input.withExternalAudio('$inDir/${c['audio']}');
    var style = _styleFor(c);
    final whiteText = style.color == OverlayTextColor.white;
    List<RecitationSegment> segments = c['long'] == true
        ? [longSegment(start: 0.5, end: 5.5)]
        : referenceSegments(offset: 0.3);
    if (c['edited'] == true) {
      // يوم 10: نفس عمليات المحرر (segment_edits.dart) على مقاطع التحليل:
      // تغيير آية، تحريك حدود، إضافة مقطع بنص المستخدم، وحجم خاص بمقطع
      // بيلحقه بعد الإضافة. التصدير لازم يطلّع النتيجة المعدّلة بالضبط.
      final edited = await _manualEdits(segments, style.segmentScales);
      segments = edited.$1;
      style = style.copyWith(segmentScales: edited.$2);
      result['edited'] = [for (final s in segments) s.describe()];
      if (segments.length != 4 ||
          segments[2].ref != '50:29' ||
          (segments[2].start - 4.2).abs() > 1e-6 ||
          (segments[2].end - 5.4).abs() > 1e-6 ||
          segments[3].userText != _userText ||
          !segments[3].isVisible) {
        problems.add('التعديلات اليدوية ما انطبقت زي المتوقع: ${result['edited']}');
      }
    }
    // يوم 11: أدوات الفيديو (قص، صوت، دمج، تغميق) من cases.json.
    final tools = c['tools'] == null ? null : VideoTools.fromJson(c['tools']);
    OverlayTranslationTexts? trTexts;
    if (c['translation'] != null) {
      trTexts = await TranslationRepository.instance.textsFor(style.translation);
      final t = style.translation;
      final seg = segments.firstWhere((x) => x.surah != null && x.ayah != null);
      result['trAyah'] = t.ayah == null ? null : trTexts.ayahText(t.ayah!, seg.surah!, seg.ayah!);
      result['trTafsir'] = t.tafsir == null ? null : trTexts.tafsirText(t.tafsir!, seg.surah!, seg.ayah!);
      if (t.ayah != null && result['trAyah'] == null) problems.add('ترجمة الآية ما انحمّلت (${t.ayah})');
      if (t.tafsir != null && result['trTafsir'] == null) problems.add('ترجمة التفسير ما انحمّلت (${t.tafsir})');
    }
    final req = ExportRequest(
        input: input,
        segments: segments,
        style: style,
        translations: trTexts,
        surahNames: _surahNames,
        keepWorkFiles: true,
        tools: tools,
        // يوم 14: دقة التصدير المختارة من زر الجودة بالمحرر.
        quality: c['quality'] is int
            ? ExportQuality(maxShortSide: c['quality'] as int)
            : ExportQuality.original);
    final (trimStart, _) = req.trimWindow;
    final darken = req.effectiveTools.darken;

    final done = Completer<(ExportStatus, ExportPlan?, String?)>();
    await tester.pumpWidget(MaterialApp(
      home: ExportScreen(
        key: ValueKey(name),
        request: req,
        autoStart: true,
        onFinished: (s, p, w) {
          if (!done.isCompleted) done.complete((s, p, w));
        },
      ),
    ));
    if (c['cancel'] == true) {
      // إلغاء بنص الترميز: الزر نفسه بالشاشة.
      await Future<void>.delayed(const Duration(seconds: 8));
      await tester.tap(find.text('إلغاء'));
    } else if (c['background'] == true) {
      // الـ CI بيضغط Home (التطبيق بالخلفية) وبيفحص الخدمة والإشعار، وبعدين
      // بيرجّع التطبيق (tool/e2e/run_export_e2e.sh).
      await Future<void>.delayed(const Duration(seconds: 4));
      File('$outDir/GO_HOME').writeAsStringSync(name);
    }
    final (status, plan, workDir) =
        await done.future.timeout(const Duration(minutes: 8));
    if (c['cancel'] == true) {
      result['status'] = status.phase.name;
      if (status.phase != ExportPhase.cancelled) {
        problems.add('الإلغاء ما اشتغل: ${status.phase.name}');
      }
      if (plan != null && File(plan.outputPath).existsSync()) {
        problems.add('الملف المؤقت لسا موجود بعد الإلغاء');
      }
      return result..['problems'] = problems..['ok'] = problems.isEmpty;
    }
    result['status'] = status.phase.name;
    result['elapsedMs'] = status.elapsedMs;
    result['encoder'] = status.videoEncoder;
    result['savedToGallery'] = status.savedToGallery;
    result['galleryPath'] = status.galleryPath;
    if (status.phase != ExportPhase.done || plan == null) {
      problems.add('ما خلص: ${status.phase.name} ${status.error?.name} ${status.errorDetail}');
      return result..['problems'] = problems..['ok'] = false;
    }
    if (!status.savedToGallery) problems.add('ما انحفظ بالمعرض');
    final out = status.outputPath!;
    final W = plan.size.width, H = plan.size.height;
    result['planSize'] = '${W}x$H';
    result['band'] = plan.band.toString();

    // 1) الأبعاد (مستقيم)، المدة، fps، الصوت.
    final oi = await VideoInfoReader.read(out);
    result['output'] = oi.toString();
    if (oi.rotatedWidth != W || oi.rotatedHeight != H) {
      problems.add('أبعاد الناتج ${oi.rotatedWidth}x${oi.rotatedHeight} بدل ${W}x$H');
    }
    final wantMs = ((req.outputDuration ?? info.durationSeconds) * 1000).round();
    if ((oi.durationMs - wantMs).abs() > 250) {
      problems.add('المدة ${oi.durationMs}ms بدل ${wantMs}ms');
    }
    if (info.fps > 0 && oi.fps > 0 && (oi.fps - info.fps).abs() > 1.0) {
      problems.add('fps ${oi.fps} بدل ${info.fps}');
    }
    final wantAudio = plan.hasAudio;
    result['audioKind'] = plan.audio.kind;
    if (oi.hasAudioTrack != wantAudio) problems.add('الصوت: ${oi.hasAudioTrack}');
    if (W.isOdd || H.isOdd) problems.add('أبعاد فردية');
    if (c['quality'] is int) {
      final q = c['quality'] as int;
      final short = W < H ? W : H;
      result['quality'] = q;
      if ((short - q).abs() > 2) problems.add('الدقة: أقصر ضلع $short بدل $q');
    }

    // يوم 14: عدد كتل النص (مفصولة بأسطر فاضية) بصورة نص أول مقطع. حالة
    // الترجمة لازم يكون فيها كتل أكثر من نفس الحالة بلا ترجمة (compareBlocks).
    // الفحص التالي بيقارن الناتج بالصورة نفسها، فالترجمة لازم تطلع بالفيديو كمان.
    {
      final ov0 = await decodePngRgba(File(plan.cues.first.png).readAsBytesSync());
      var blocks = 0, gap = 99;
      for (var y = 0; y < plan.band.height; y++) {
        var ink = false;
        for (var x = 0; x < W && !ink; x++) {
          if (ov0[(y * W + x) * 4 + 3] > 40) ink = true;
        }
        if (ink) {
          if (gap >= 6) blocks++;
          gap = 0;
        } else {
          gap++;
        }
      }
      result['textBlocks'] = blocks;
      _blocksByCase[name] = blocks;
      final base = _blocksByCase[c['compareBlocks']];
      if (c['compareBlocks'] != null) {
        if (base == null) {
          problems.add('حالة المقارنة ${c['compareBlocks']} ما اشتغلت قبل');
        } else if (blocks <= base) {
          problems.add('كتل النص $blocks مش أكثر من $base بلا ترجمة (الترجمة ما انرسمت؟)');
        }
      }
    }

    // 2) الإطارات: النص بمكانه وبشكله (منتصف كل مقطع + نص الـ fade).
    final tl = req.timeline;
    final checks = <FrameCheck>[];
    final times = <(int, double)>[];
    for (var i = 0; i < tl.items.length; i++) {
      final it = tl.items[i];
      times.add((i, (it.start + it.holdEnd) / 2));
    }
    // لحظة بنص أول fade in (شفافية ~0.5).
    final first = tl.items.first;
    times.add((0, first.start + tl.config.fadeIn / 2));
    for (final (i, t) in times) {
      final alpha = tl.opacityOf(tl.items[i], t);
      final us = (t * 1e6).round();
      final outF = await VideoInfoReader.frameRgba(out, us, W, H);
      // يوم 11: لحظة الناتج t = لحظة الأصل t + بداية القص.
      final srcUs = ((t + trimStart) * 1e6).round();
      final srcRaw = await VideoInfoReader.frameRgba(videoPath, srcUs, W, H);
      // التغميق: المتوقع = الأصل × (1 − d) (زي طبقة المعاينة السودا بشفافية d).
      final srcF = darken <= 0
          ? srcRaw
          : Uint8List.fromList([
              for (var q = 0; q < srcRaw.length; q++) q % 4 == 3 ? srcRaw[q] : (srcRaw[q] * (1 - darken)).round()
            ]);
      final ov = await decodePngRgba(File(plan.cues[i].png).readAsBytesSync());
      final b = plan.band;
      final expected = Uint8List.fromList(srcF);
      var textN = 0;
      double textErr = 0, textVsSrc = 0;
      var expFirst = -1, outFirst = -1;
      var shN = 0;
      double shExp = 0, shOut = 0, shMae = 0;
      for (var y = 0; y < b.height; y++) {
        var rowExpInk = false, rowOutInk = false;
        for (var x = 0; x < W; x++) {
          final o = (y * W + x) * 4;
          final a = ov[o + 3] / 255 * alpha;
          final p = ((b.top + y) * W + x) * 4;
          for (var k = 0; k < 3; k++) {
            expected[p + k] = (srcF[p + k] * (1 - a) + ov[o + k] * a).round();
          }
          final a1 = ov[o + 3] / 255;
          if (alpha > 0.95 && a1 > 0.08 && a1 < 0.97) {
            final lum = (ov[o] + ov[o + 1] + ov[o + 2]) / 3;
            if (whiteText ? lum < 60 : lum > 195) {
              shN++;
              for (var k = 0; k < 3; k++) {
                shExp += (expected[p + k] - srcF[p + k]).abs();
                shOut += (outF[p + k] - srcF[p + k]).abs();
                shMae += (outF[p + k] - expected[p + k]).abs();
              }
            }
          }
          if (a > 0.6) {
            textN++;
            for (var k = 0; k < 3; k++) {
              textErr += (outF[p + k] - expected[p + k]).abs();
              textVsSrc += (outF[p + k] - srcF[p + k]).abs();
            }
            rowExpInk = true;
          }
          if ((outF[p] - srcF[p]).abs() + (outF[p + 1] - srcF[p + 1]).abs() +
                  (outF[p + 2] - srcF[p + 2]).abs() >
              240) {
            rowOutInk = true;
          }
        }
        if (rowExpInk && expFirst < 0) expFirst = b.top + y;
        if (rowOutInk && outFirst < 0) outFirst = b.top + y;
      }
      double outside = 0, outsideLin = 0, outsideRaw = 0;
      var outsideN = 0;
      double lin(int v) => math.pow(v / 255, 2.2).toDouble();
      int unlin(double v) => (math.pow(v.clamp(0, 1), 1 / 2.2) * 255).round();
      for (var y = 0; y < H; y += 7) {
        if (y >= b.top && y < b.bottom) continue;
        for (var x = 0; x < W; x += 7) {
          final p = (y * W + x) * 4;
          for (var k = 0; k < 3; k++) {
            outside += (outF[p + k] - srcF[p + k]).abs();
            outsideRaw += (outF[p + k] - srcRaw[p + k]).abs();
            if (darken > 0) outsideLin += (outF[p + k] - unlin(lin(srcRaw[p + k]) * (1 - darken))).abs();
          }
          outsideN += 3;
        }
      }
      if (darken > 0 && outsideN > 0) {
        // للتقرير: Media3 بيغمّق بفضاء gamma (زي المعاينة) ولا linear؟
        (result['darkenCheck'] ??= <Object?>[]) as List<Object?>;
        (result['darkenCheck'] as List<Object?>).add({
          't': t,
          'vsGamma': outside / outsideN,
          'vsLinear': outsideLin / outsideN,
          'vsUndarkened': outsideRaw / outsideN,
        });
        if (outsideRaw / outsideN < 4) problems.add('t=$t: التغميق ما بيّن بالناتج');
        // المقارنة اللي تحت بالأقرب (gamma هو المطابق للمعاينة؛ linear بنسجّله).
        if (outsideLin < outside) outside = outsideLin;
      }
      final chk = FrameCheck(
        t,
        alpha,
        textN == 0 ? -1 : textErr / (textN * 3),
        textN == 0 ? -1 : textVsSrc / (textN * 3),
        outsideN == 0 ? 0 : outside / outsideN,
        expFirst,
        outFirst,
      );
      if (shN > 0) {
        chk.shadowN = shN;
        chk.shadowExpDiff = shExp / (shN * 3);
        chk.shadowOutDiff = shOut / (shN * 3);
        chk.shadowMae = shMae / (shN * 3);
      }
      checks.add(chk);
      // صورة مقارنة (المتوقع فوق، الناتج تحت) مصغّرة ×4، بمجلد e2e_out.
      final f = 4;
      final sw = W ~/ f, sh = H ~/ f;
      final both = Uint8List(sw * sh * 2 * 4)
        ..setAll(0, shrink(expected, W, H, f))
        ..setAll(sw * sh * 4, shrink(outF, W, H, f));
      final png = await encodePng(both, sw, sh * 2);
      File('$outDir/${name}_t${t.toStringAsFixed(2)}.png').writeAsBytesSync(png);
      // بدقة كاملة: شريط النص (المتوقع = المعاينة فوق الأصل، والناتج) لمقطع
      // واحد بكل حالة (الثاني لو موجود: آخر جزء من 50:27 مع علامة الرقم).
      if (i == math.min(1, tl.items.length - 1) && alpha > 0.95 && times.indexOf((i, t)) == i) {
        final bytes = b.height * W * 4, off = b.top * W * 4;
        File('$outDir/${name}_band_expected.png').writeAsBytesSync(await encodePng(
            Uint8List.sublistView(expected, off, off + bytes), W, b.height));
        File('$outDir/${name}_band_output.png').writeAsBytesSync(await encodePng(
            Uint8List.sublistView(outF, off, off + bytes), W, b.height));
      }

      if (alpha > 0.95) {
        if (chk.maeTextVsSource < 25) {
          problems.add('t=$t: النص مش ظاهر بالناتج (فرق عن الأصل ${chk.maeTextVsSource.toStringAsFixed(1)})');
        }
        // ترميز H.264 بيغبّش أطراف الحروف الرفيعة شوي (خصوصاً الكتلة الطويلة
        // المصغّرة)، فالحد نسبي من فرق النص عن الأصل.
        if (chk.maeText > 40 ||
            (chk.maeText > 0.3 * chk.maeTextVsSource && c['expectShadow'] != true)) {
          problems.add('t=$t: النص مختلف عن المعاينة (MAE ${chk.maeText.toStringAsFixed(1)})');
        }
        if (c['expectShadow'] == true) {
          // الظل لازم يبين بالناتج بنفس قوته بالمعاينة (على خلفية رمادية متوسطة
          // عشان الظل الأسود والأبيض الاثنين بيبينوا).
          if (chk.shadowN < 1500) {
            problems.add('t=$t: بكسلات الظل قليلة (${chk.shadowN}) — القياس ما بيدل على شي');
          } else if (chk.shadowExpDiff < 8) {
            problems.add('t=$t: الظل المتوقع ضعيف جداً (${chk.shadowExpDiff.toStringAsFixed(1)}) عالخلفية');
          } else {
            final ratio = chk.shadowOutDiff / chk.shadowExpDiff;
            if (ratio < 0.7 || ratio > 1.4) {
              problems.add('t=$t: الظل بالناتج مختلف عن المعاينة (نسبة ${ratio.toStringAsFixed(2)}، '
                  'متوقع ${chk.shadowExpDiff.toStringAsFixed(1)} ناتج ${chk.shadowOutDiff.toStringAsFixed(1)})');
            }
          }
        }
        if (c['skipFirstRow'] != true &&
            chk.expectedFirstRow >= 0 &&
            (chk.outFirstRow - chk.expectedFirstRow).abs() > (style.shadow ? 10 : 6)) {
          problems.add('t=$t: أول سطر عند ${chk.outFirstRow} بدل ${chk.expectedFirstRow}');
        }
      } else if (chk.maeText > 40) {
        problems.add('t=$t (fade ${alpha.toStringAsFixed(2)}): MAE ${chk.maeText.toStringAsFixed(1)}');
      }
      if (chk.maeOutside > 8) {
        problems.add('t=$t: تغيّر برا شريط النص (${chk.maeOutside.toStringAsFixed(1)})');
      }
    }
    result['frames'] = [for (final k in checks) k.toJson()];
    // نسخة من الناتج وصور النص للتقرير.
    File(out).copySync('$outDir/$name.mp4');
    if (plan.cues.isNotEmpty) File(plan.cues.first.png).copySync('$outDir/${name}_cue0.png');
    // يوم 11: مستوى الصوت (RMS) بالناتج مقابل المتوقع من الكسب والدمج.
    if (c['audioLevel'] == true && plan.hasAudio) {
      final tmp = Directory('${outDir}/wav_$name')..createSync(recursive: true);
      Future<double> rms(String path, double from, double to) async {
        final wav = await NativeAudioDecoder.ensureWav(path, tmp);
        final a = WavAudio.decode(File(wav).readAsBytesSync());
        final i0 = (from * a.sampleRate).round().clamp(0, a.samples.length);
        final i1 = (to * a.sampleRate).round().clamp(i0, a.samples.length);
        var acc = 0.0;
        for (var i = i0; i < i1; i++) {
          acc += a.samples[i] * a.samples[i];
        }
        return i1 > i0 ? math.sqrt(acc / (i1 - i0)) : 0;
      }

      final d = req.outputDuration ?? info.durationSeconds;
      final outR = await rms(out, 1, d - 1);
      final vg = plan.audio.videoGain, eg = plan.audio.externalGain;
      final vR = vg > 0 ? await rms(videoPath, trimStart + 1, trimStart + d - 1) : 0.0;
      final eR = eg > 0 && input.externalAudioPath != null
          ? await rms(input.externalAudioPath!, trimStart + 1, trimStart + d - 1)
          : 0.0;
      // مصدرين مختلفين بالتردد (440 و660Hz) = مش مترابطين: الطاقات بتنجمع.
      final want = math.sqrt(math.pow(vg * vR, 2) + math.pow(eg * eR, 2));
      result['audioRms'] = {'out': outR, 'want': want, 'video': vR, 'external': eR, 'vg': vg, 'eg': eg};
      final ratio = want > 0 ? outR / want : 0;
      if (ratio < 0.7 || ratio > 1.4) {
        problems.add('مستوى الصوت ${outR.toStringAsFixed(4)} بدل ${want.toStringAsFixed(4)} (نسبة ${ratio.toStringAsFixed(2)})');
      }
    }

    // يوم 13: الأجزاء المحذوفة من مساري الصوت = صمت في الناتج، والمحفوظة بمستواها.
    if (c['audioKeep'] == true && plan.hasAudio) {
      final tmp = Directory('${outDir}/wavk_$name')..createSync(recursive: true);
      final cache = <String, MonoAudio>{};
      Future<double> rmsK(String path, double from, double to) async {
        final a = cache[path] ??= WavAudio.decode(File(await NativeAudioDecoder.ensureWav(path, tmp)).readAsBytesSync());
        final i0 = (from * a.sampleRate).round().clamp(0, a.samples.length);
        final i1 = (to * a.sampleRate).round().clamp(i0, a.samples.length);
        var acc = 0.0;
        for (var i = i0; i < i1; i++) {
          acc += a.samples[i] * a.samples[i];
        }
        return i1 > i0 ? math.sqrt(acc / (i1 - i0)) : 0;
      }

      final vg = plan.audio.videoGain, eg = plan.audio.externalGain;
      final vKeep = plan.videoKeep, eKeep = plan.externalKeep;
      bool inK(List<(double, double)>? k, double t) => k == null || k.any((r) => t >= r.$1 && t < r.$2);
      final windows = <Map<String, Object?>>[];
      for (final w in (c['audioWindows'] as List)) {
        final a = (w[0] as num).toDouble(), b = (w[1] as num).toDouble();
        final mid = (a + b) / 2;
        final v = vg > 0 && inK(vKeep, mid) ? vg * await rmsK(videoPath, trimStart + a, trimStart + b) : 0.0;
        // يوم 14: لحظة الناتج t = لحظة الملف trimStart + t − الإزاحة.
        final off = plan.externalOffsetSeconds;
        final e = eg > 0 && inK(eKeep, mid) && input.externalAudioPath != null
            ? eg * await rmsK(input.externalAudioPath!, trimStart + a - off, trimStart + b - off)
            : 0.0;
        final want = math.sqrt(v * v + e * e);
        final got = await rmsK(out, a, b);
        windows.add({'from': a, 'to': b, 'want': want, 'got': got});
        if (want < 1e-4) {
          if (got > 0.01) problems.add('صوت في جزء محذوف [$a–$b]: ${got.toStringAsFixed(4)}');
        } else {
          final r = got / want;
          if (r < 0.6 || r > 1.5) {
            problems.add('مستوى [$a–$b] ${got.toStringAsFixed(4)} بدل ${want.toStringAsFixed(4)}');
          }
        }
      }
      result['audioWindows'] = windows;
      result['audioKeep'] = plan.toJson()['audioKeep'];
      result['externalOffsetMs'] = plan.toJson()['externalOffsetMs'];
    }

    if (workDir != null) {
      try {
        Directory(workDir).deleteSync(recursive: true);
      } catch (_) {}
    }
  } catch (e, st) {
    problems.add('استثناء: $e\n$st');
  } finally {
    // بين الحالات: نرجع شاشة فاضية.
    await tester.pumpWidget(const SizedBox.shrink());
  }
  result['problems'] = problems;
  result['ok'] = problems.isEmpty;
  return result;
}


const Map<int, String> _surahNames = {50: 'سُوْرَةُ ق', 2: 'سُوْرَةُ البَقَرَة'};

const String _userText = 'اللهم تقبّل منا';

/// تعديلات يدوية زي ما المستخدم بيعملها بالخط الزمني (يوم 10).
Future<(List<RecitationSegment>, Map<int, Map<OverlayElement, double>>)> _manualEdits(
    List<RecitationSegment> segs, Map<int, Map<OverlayElement, double>> scales) async {
  final bytes = await rootBundle.load('assets/quran/quran_data.json.gz');
  final text = QuranTextSource.fromSeedBundle(bytes.buffer.asUint8List());
  var s = segs;
  var sc = {...scales, 2: {OverlayElement.ayah: 1.15}};
  void run(SegmentEdit e) {
    s = e.segments;
    sc = e.remapScales(sc);
  }

  run(changeAyah(text, s, 2, 50, 29)); // 50:28 → 50:29 (آية غلط اتصلّحت)
  run(setBounds(s, 2, 4.2, 5.4, duration: 7)); // التوقيت انزاح ثانية
  run(insertSegment(s, buildUserTextSegment(start: 5.6, end: 6.8, userText: _userText))!);
  return (s, sc);
}

/// شكل الحالة من cases.json: لون، شدة ظل (`shadowStrength` 0..1، أو `shadow:true`
/// القديم = 0.7)، خلفية (`bg`: {mode, opacity})، وعناصر (`surahRef`، `reciter`،
/// `moveAyah`: [cx, top]، `ayahScale`، `moveTafsir`: [cx, top]).
OverlayStyle _styleFor(Map<String, dynamic> c) {
  var layout = OverlayLayout.reference;
  if (c['surahRef'] == true) {
    layout = layout.update(OverlayElement.surahRef, (p) => p.copyWith(enabled: true));
  }
  if (c['reciter'] != null) {
    layout = layout.update(OverlayElement.reciter, (p) => p.copyWith(enabled: true));
  }
  ElementAnchor? anchor(Object? v) => v is List && v.length == 2
      ? ElementAnchor((v[0] as num).toDouble(), (v[1] as num).toDouble())
      : null;
  final ma = anchor(c['moveAyah']), mt = anchor(c['moveTafsir']);
  final sc = (c['ayahScale'] as num?)?.toDouble();
  if (ma != null || sc != null) {
    layout = layout.update(OverlayElement.ayah,
        (p) => p.copyWith(anchor: ma ?? p.anchor, scale: sc ?? p.scale));
  }
  if (mt != null) {
    layout = layout.update(OverlayElement.tafsir, (p) => p.copyWith(anchor: mt));
  }
  final bg = c['bg'] as Map<String, dynamic>?;
  // أحجام خاصة بمقاطع: {"1": {"ayah": 1.5, "tafsir": 0.7}} (رقم المقطع بالقائمة).
  final segScales = <int, Map<OverlayElement, double>>{};
  (c['segmentScales'] as Map<String, dynamic>?)?.forEach((k, v) {
    segScales[int.parse(k)] = {
      for (final e in OverlayElement.values)
        if ((v as Map)[e.name] is num) e: (v[e.name] as num).toDouble()
    };
  });
  // يوم 14: ترجمة فوق الفيديو {"ayah": "en", "tafsir": "id"} (نصوص QuranEnc من الأصول).
  final tr = c['translation'] as Map<String, dynamic>?;
  final translation = tr == null
      ? const OverlayTranslation()
      : OverlayTranslation(ayah: tr['ayah'] as String?, tafsir: tr['tafsir'] as String?);
  if (translation.ayah != null) {
    layout = layout.update(OverlayElement.translation, (p) => p.copyWith(enabled: true));
  }
  return OverlayStyle(
    translation: translation,
    segmentScales: segScales,
    color: c['color'] == 'black' ? OverlayTextColor.black : OverlayTextColor.white,
    shadowStrength: (c['shadowStrength'] as num?)?.toDouble() ??
        (c['shadow'] == true ? OverlayStyle.defaultShadowStrength : 0),
    font: c['font'] == 'amiriQuran' ? AyahFont.amiriQuran : AyahFont.kfgqpcHafs,
    tafsirMode: c['tafsir'] == 'fullUnderEachPart'
        ? TafsirMode.fullUnderEachPart
        : TafsirMode.split,
    background: bg == null
        ? const OverlayBackground()
        : OverlayBackground(
            mode: bg['mode'] == 'bar'
                ? OverlayBackgroundMode.bar
                : OverlayBackgroundMode.box,
            opacity: (bg['opacity'] as num?)?.toDouble() ?? 0.45),
    layout: layout,
    reciterName: (c['reciter'] as String?) ?? '',
  );
}
