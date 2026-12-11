// يوم 14 (بلاغ أنس 2026-12-11): تقصير آية على الخط الزمني (مثلًا 1–7 إلى 1–5)
// كان يغيّر شريطها فقط، ويبقى نصها ظاهرًا في المعاينة والتصدير حتى بداية الآية
// التالية (7). الإصلاح: النهاية التي يحرّكها المستخدم بيده تصير حد العرض
// ([RecitationSegment.holdUntil])، فيختفي النص عند النهاية الجديدة.
//
// هذه الاختبارات تفشل قبل الإصلاح وتنجح بعده.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_dub/editor/project_edit_store.dart';
import 'package:quran_dub/editor/segment_edits.dart';
import 'package:quran_dub/export/export_plan.dart';
import 'package:quran_dub/export/export_request.dart';
import 'package:quran_dub/export/video_tools.dart';
import 'package:quran_dub/overlay/overlay_timeline.dart';
import 'package:quran_dub/pipeline/project_input.dart';
import 'package:quran_dub/pipeline/recitation_segment.dart';

import '../export/fixtures.dart';

ProjectInput _input() => ProjectInput(
      videoPath: '/v.mp4',
      source: VideoSource.gallery,
      videoInfo: const VideoInfo(
          width: 1080, height: 1920, rotationDegrees: 0, durationMs: 12000, fps: 30, hasAudioTrack: true),
    );

/// آيتان: 50:27 من 1 إلى 7، و50:28 من 7 إلى 10 (مثال أنس).
List<RecitationSegment> _segs() {
  final r = referenceSegments();
  return [
    r[0].copyWith(start: 1, end: 7, part: 1, partCount: 1),
    r[2].copyWith(start: 7, end: 10),
  ];
}

void main() {
  group('تقصير نهاية الآية يقصّر ظهور نصها', () {
    test('المعاينة: النص يختفي عند النهاية الجديدة لا عند بداية التالية', () {
      final segs = _segs();
      expect(OverlayTimeline.build(segs, videoDuration: 12).cueAt(6)?.item.segment.ayah, 27);

      final cut = setBounds(segs, 0, 1, 5, duration: 12).segments;
      final tl = OverlayTimeline.build(cut, videoDuration: 12);
      expect(tl.cueAt(3)?.item.segment.ayah, 27);
      for (final t in [5.05, 5.5, 6.0, 6.9]) {
        expect(tl.cueAt(t), isNull, reason: 't=$t');
      }
      expect(tl.cueAt(8)?.item.segment.ayah, 28);
    });

    test('مدّ النهاية بعد تقصيرها يعيد ظهور النص حتى النهاية الجديدة', () {
      final cut = setBounds(_segs(), 0, 1, 5, duration: 12).segments;
      final back = setBounds(cut, 0, 1, 6.5, duration: 12).segments;
      final tl = OverlayTimeline.build(back, videoDuration: 12);
      expect(tl.cueAt(6.3)?.item.segment.ayah, 27);
      expect(tl.cueAt(6.8), isNull);
    });

    test('تحريك البداية وحدها لا يغيّر قاعدة العرض القديمة', () {
      final moved = setBounds(_segs(), 0, 2, 7, duration: 12).segments;
      expect(moved[0].holdUntil, isNull);
    });

    test('التصدير: لا يغطي نص الآية ما بعد نهايتها الجديدة', () {
      final cut = setBounds(_segs(), 0, 1, 5, duration: 12).segments;
      final req = ExportRequest(input: _input(), segments: cut, tools: const VideoTools());
      final cues = exportCuesFor(req.timeline, (i) => '$i.png');
      final first = cues.firstWhere((c) => req.timeline.items[c.index].segment.ayah == 27);
      expect(first.end, closeTo(5, 1e-9));
      // ولا أي نص بين 5 و7.
      for (final c in cues) {
        expect(c.end <= 5 + 1e-9 || c.start >= 7 - 1e-9, isTrue, reason: '${c.start}–${c.end}');
      }
    });

    test('التصدير مع القص: الحد ينزاح مع المقاطع', () {
      final cut = setBounds(_segs(), 0, 1, 5, duration: 12).segments;
      final req = ExportRequest(input: _input(), segments: cut, tools: const VideoTools(trimStart: 2));
      expect(req.timeline.cueAt(2.5)?.item.segment.ayah, 27); // 4.5 في الأصل
      expect(req.timeline.cueAt(3.5), isNull); // 5.5 في الأصل
    });

    test('التراجع: اللقطة السابقة كما هي (النص يعود حتى 7)', () {
      final original = _segs();
      final cut = setBounds(original, 0, 1, 5, duration: 12).segments;
      expect(original[0].holdUntil, isNull);
      expect(OverlayTimeline.build(original, videoDuration: 12).cueAt(6)?.item.segment.ayah, 27);
      expect(OverlayTimeline.build(cut, videoDuration: 12).cueAt(6), isNull);
    });

    test('الحفظ وإعادة الفتح: النهاية الجديدة محفوظة', () async {
      final dir = Directory.systemTemp.createTempSync('ayah_end');
      addTearDown(() => dir.deleteSync(recursive: true));
      final cut = setBounds(_segs(), 0, 1, 5, duration: 12).segments;
      await ProjectEditStore(File('${dir.path}/e.json')).save(cut);
      final loaded = (await ProjectEditStore(File('${dir.path}/e.json')).load())!;
      expect(loaded[0].holdUntil, closeTo(5, 1e-9));
      expect(OverlayTimeline.build(loaded, videoDuration: 12).cueAt(6), isNull);
    });
  });
}
