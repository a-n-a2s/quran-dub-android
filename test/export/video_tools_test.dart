import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_dub/editor/project_edit_store.dart';
import 'package:quran_dub/export/export_request.dart';
import 'package:quran_dub/export/export_settings.dart';
import 'package:quran_dub/export/video_tools.dart';
import 'package:quran_dub/overlay/overlay_layout.dart';
import 'package:quran_dub/overlay/overlay_style.dart';
import 'package:quran_dub/pipeline/project_input.dart';
import 'package:quran_dub/pipeline/recitation_segment.dart';

import 'fixtures.dart';

VideoInfo _info({bool audio = true, int ms = 7000}) => VideoInfo(
    width: 1080, height: 1920, rotationDegrees: 0, durationMs: ms, fps: 30, hasAudioTrack: audio);

ProjectInput _input({bool audio = true, String? ext}) {
  final p = ProjectInput(videoPath: '/v.mp4', source: VideoSource.gallery, videoInfo: _info(audio: audio));
  return ext == null ? p : p.withExternalAudio(ext);
}

void main() {
  group('القص على المقاطع (مش حذف)', () {
    test('نفس الطول والترتيب، انزياح، واللي برا بيختفي، واللي على الحد بينقص', () {
      final segs = referenceSegments(); // 0.2–2.0، 2.0–3.6، 3.6–5.4
      final out = trimSegments(segs, 1.0, 4.0);
      expect(out.length, segs.length);
      expect(out[0].start, 0);
      expect(out[0].end, closeTo(1.0, 1e-9));
      expect(out[1].start, closeTo(1.0, 1e-9));
      expect(out[1].end, closeTo(2.6, 1e-9));
      expect(out[2].start, closeTo(2.6, 1e-9));
      expect(out[2].end, closeTo(3.0, 1e-9)); // انقص عند الحد
      expect(out.every((s) => s.isVisible), isTrue);
      final out2 = trimSegments(segs, 2.1, 3.0);
      expect(out2[0].isVisible, isFalse); // كلها قبل البداية
      expect(out2[2].isVisible, isFalse); // كلها بعد النهاية
      expect(out2[1].isVisible, isTrue);
      expect(out2[1].text, segs[1].text);
    });

    test('بدون قص = نفس القائمة', () {
      final segs = referenceSegments();
      expect(identical(trimSegments(segs, 0, double.infinity), segs), isTrue);
    });

    test('المقاطع المعدّلة يدوياً بتنزاح كمان، والخط الزمني بيحافظ على مكان كل مقطع (segmentStyles)', () {
      final segs = editedSegments(); // 0.5–2.6، 2.6–4.6، 4.6–6.3 (نص مستخدم)
      final style = OverlayStyle(segmentStyles: {
        2: const OverlayStyle(shadowStrength: 1),
      }, segmentScales: {
        1: {OverlayElement.ayah: 1.3},
      });
      final req = ExportRequest(
        input: _input(),
        segments: segs,
        style: style,
        tools: const VideoTools(trimStart: 1.0, trimEnd: 6.0),
      );
      final tl = req.timeline;
      expect(req.outputDuration, closeTo(5.0, 1e-9));
      final byIndex = {for (final it in tl.items) it.index: it};
      expect(byIndex.keys.toSet(), {0, 1, 2});
      expect(byIndex[0]!.start, 0);
      expect(byIndex[1]!.start, closeTo(1.6, 1e-9));
      expect(byIndex[2]!.start, closeTo(3.6, 1e-9));
      expect(byIndex[2]!.holdEnd, lessThanOrEqualTo(5.0 + 1e-9));
      // المفاتيح ما تغيّرت.
      expect(req.style.segmentStyles.keys, [2]);
      expect(req.style.segmentScales.keys, [1]);
    });
  });

  group('VideoTools', () {
    test('ضبط على المدة: حدود، أقل مدة، والنهاية بآخر المقطع = null', () {
      var t = const VideoTools(trimStart: -3, trimEnd: 99).normalized(10);
      expect(t.trimStart, 0);
      expect(t.trimEnd, isNull);
      t = const VideoTools(trimStart: 5, trimEnd: 5.2).normalized(10);
      expect(t.trimEnd! - t.trimStart, greaterThanOrEqualTo(kMinTrimmedDuration - 1e-9));
      t = const VideoTools(trimStart: 9.8).normalized(10);
      expect(t.trimStart, lessThanOrEqualTo(10 - kMinTrimmedDuration));
      expect(const VideoTools(darken: 0.9).normalized(10).darken, kMaxDarken);
      expect(const VideoTools(trimStart: 2, trimEnd: 7).trimmedDuration(10), 5);
      expect(const VideoTools().isTrimmed(10), isFalse);
      expect(const VideoTools(trimStart: 1).isTrimmed(10), isTrue);
    });

    test('JSON ذهاب ورجوع، وقيم غلط بتنضبط', () {
      const t = VideoTools(
          trimStart: 1.25, trimEnd: 5.5, originalVolume: 0.4, originalMuted: true, recitationVolume: 0.8, darken: 0.3);
      expect(VideoTools.fromJson(jsonDecode(jsonEncode(t.toJson()))), t);
      final bad = VideoTools.fromJson({'originalVolume': 7, 'darken': -1, 'trimStart': -2});
      expect(bad.originalVolume, 1);
      expect(bad.darken, 0);
      expect(bad.trimStart, 0);
      expect(VideoTools.fromJson('x'), const VideoTools());
    });

    test('الافتراضي: مع ملف تلاوة منفصل، صوت المقطع مكتوم (زي الأيام اللي قبل)', () {
      expect(VideoTools.defaultsFor(_input()).originalMuted, isFalse);
      expect(VideoTools.defaultsFor(_input(ext: '/a.m4a')).originalMuted, isTrue);
    });

    test('سحب مقابض القص: ما بيتخطى التاني وبيضل جوا المدة', () {
      var (s, e) = dragTrimHandle(start: 1, end: 5, duration: 10, isStart: true, to: 4.8);
      expect((s, e), (4.0, 5.0));
      (s, e) = dragTrimHandle(start: 1, end: 5, duration: 10, isStart: true, to: -3);
      expect(s, 0);
      (s, e) = dragTrimHandle(start: 1, end: 5, duration: 10, isStart: false, to: 1.2);
      expect(e, 2.0);
      (s, e) = dragTrimHandle(start: 1, end: 5, duration: 10, isStart: false, to: 40);
      expect(e, 10);
    });
  });

  group('مصدر الصوت مع الأدوات', () {
    test('الأصل بكسب، كتم = بدون صوت، تلاوة لحالها، ودمج', () {
      final a = ExportAudio.forInput(_input(), const VideoTools(originalVolume: 0.5));
      expect(a, isA<OriginalAudio>());
      expect(a.videoGain, 0.5);
      expect(ExportAudio.forInput(_input(), const VideoTools(originalMuted: true)), isA<NoAudio>());
      final ext = _input(ext: '/a.m4a');
      final only = ExportAudio.forInput(ext, VideoTools.defaultsFor(ext));
      expect(only, isA<ExternalAudio>());
      expect(only.externalGain, 1);
      final mix = ExportAudio.forInput(ext, const VideoTools(originalVolume: 0.3, recitationVolume: 0.9));
      expect(mix, isA<MixedAudio>());
      expect(mix.toJson(), {'kind': 'mix', 'path': '/a.m4a', 'videoGain': 0.3, 'externalGain': 0.9});
      // فيديو بدون صوت + تلاوة: التلاوة بس.
      final noTrack = ProjectInput(
              videoPath: '/v.mp4', source: VideoSource.gallery, videoInfo: _info(audio: false))
          .withExternalAudio('/a.m4a');
      expect(ExportAudio.forInput(noTrack, const VideoTools()), isA<ExternalAudio>());
    });
  });

  group('الخطة', () {
    test('القص والتغميق والدمج بالخطة، والمدة والمقاطع على خط الناتج', () {
      final req = ExportRequest(
        input: _input(ext: '/a.m4a'),
        segments: referenceSegments(),
        tools: const VideoTools(trimStart: 1.0, trimEnd: 5.0, originalVolume: 0.25, darken: 0.3),
      );
      final p = planForRequest(req, id: 'x', workDir: '/w', now: DateTime(2026, 11, 28));
      final j = jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>;
      expect(j['trim'], {'startMs': 1000, 'endMs': 5000});
      expect(j['darken'], 0.3);
      expect(j['durationMs'], 4000);
      expect(j['audio']['kind'], 'mix');
      expect(j['audio']['videoGain'], 0.25);
      final cues = j['cues'] as List;
      expect(cues.length, 3);
      expect((cues.first as Map)['start'], 0);
      expect((cues.last as Map)['end'], lessThanOrEqualTo(4.0));
    });

    test('بدون أدوات: نفس خطة يوم 10 (بدون قص)', () {
      final req = ExportRequest(input: _input(), segments: referenceSegments());
      final p = planForRequest(req, id: 'x', workDir: '/w', now: DateTime(2026));
      final j = jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>;
      expect(j['trim'], {'startMs': 0, 'endMs': null});
      expect(j['durationMs'], 7000);
      expect(j['darken'], 0);
      expect(j['audio']['kind'], 'original');
    });
  });

  test('الأدوات بتنحفظ مع تعديلات المشروع', () async {
    final dir = await Directory.systemTemp.createTemp('tools');
    addTearDown(() => dir.delete(recursive: true));
    final store = ProjectEditStore(File('${dir.path}/e.json'));
    const t = VideoTools(trimStart: 2, darken: 0.2, originalMuted: true);
    await store.save(referenceSegments(), base: 'b', tools: t);
    final back = await store.loadEdits(base: 'b');
    expect(back!.tools, t);
    await store.save(referenceSegments(), base: 'b');
    expect((await store.loadEdits(base: 'b'))!.tools, isNull);
  });
}
