// يوم 13 (بلاغ أنس 2026-12-11): حذف آية من الخط الزمني كان يزيلها من الخط
// الزمني فقط، ويبقى نص ظاهر مكانها في المعاينة والتصدير.
//
// السبب الحقيقي: [OverlayTimeline] يُبقي نص كل مقطع ظاهرًا "حتى بداية المقطع
// التالي". بعد حذف مقطع يصبح "التالي" للمقطع السابق هو ما بعد المحذوف، فيمتد
// نص السابق فوق وقت المحذوف كله. الإصلاح: الحذف يضع حد عرض
// ([RecitationSegment.holdUntil]) على السابق عند بداية المحذوف.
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
          width: 1080, height: 1920, rotationDegrees: 0, durationMs: 7000, fps: 30, hasAudioTrack: true),
    );

/// 50:27 جزء 1 (0.2–2.0)، جزء 2 (2.0–3.6)، 50:28 (3.6–5.4).
List<RecitationSegment> _segs() => referenceSegments();

void main() {
  group('حذف مقطع يزيله من المعاينة والتصدير', () {
    test('المعاينة: وقت المحذوف بلا نص (لا يظهر نص السابق ولا المحذوف)', () {
      final segs = _segs();
      final before = OverlayTimeline.build(segs, videoDuration: 7);
      expect(before.cueAt(4.5)?.item.segment.ayah, 28);

      final after = deleteSegment(null, segs, 2).segments; // حذف 50:28
      final tl = OverlayTimeline.build(after, videoDuration: 7);
      for (final t in [3.7, 4.0, 4.5, 5.3]) {
        expect(tl.cueAt(t), isNull, reason: 't=$t');
      }
      // ما قبل المحذوف لم يتغيّر.
      expect(tl.cueAt(2.5)?.item.segment.part, 2);
      expect(tl.cueAt(2.5)?.item.segment.text, before.cueAt(2.5)?.item.segment.text);
    });

    test('حذف مقطع في الوسط: يظهر التالي في وقته، ولا شيء في وقت المحذوف', () {
      final segs = [
        ..._segs(),
        _segs()[2].copyWith(start: 5.4, end: 6.5, ayah: 29),
      ];
      final after = deleteSegment(null, segs, 2).segments; // حذف 50:28
      final tl = OverlayTimeline.build(after, videoDuration: 7);
      expect(tl.cueAt(4.5), isNull);
      expect(tl.cueAt(6.0)?.item.segment.ayah, 29);
    });

    test('حذف جزء من آية مقسومة: الجزء الآخر لا يمتد فوق وقت المحذوف', () {
      final after = deleteSegment(null, _segs(), 1).segments; // حذف 50:27 (2/2)
      final tl = OverlayTimeline.build(after, videoDuration: 7);
      expect(tl.cueAt(1.0)?.item.segment.ayah, 27);
      expect(tl.cueAt(2.5), isNull);
      expect(tl.cueAt(4.0)?.item.segment.ayah, 28);
    });

    test('سحب نهاية السابق بعد الحذف يمدّ عرضه حتى النهاية الجديدة', () {
      final after = deleteSegment(null, _segs(), 2).segments;
      final moved = setBounds(after, 1, 2.0, 4.6, duration: 7).segments;
      final tl = OverlayTimeline.build(moved, videoDuration: 7);
      expect(tl.cueAt(4.4)?.item.segment.part, 2);
      expect(tl.cueAt(4.7), isNull);
    });

    test('التصدير: المقطع المحذوف غير موجود في الإطارات المصدّرة', () {
      final after = deleteSegment(null, _segs(), 2).segments;
      final req = ExportRequest(input: _input(), segments: after, tools: const VideoTools());
      final cues = exportCuesFor(req.timeline, (i) => '$i.png');
      expect(cues.length, 2);
      expect(req.timeline.items.any((it) => it.segment.ayah == 28), isFalse);
      // لا يغطي أي نص وقت المحذوف (3.6–5.4).
      for (final c in cues) {
        expect(c.end <= 3.6 + 1e-9 || c.start >= 5.4, isTrue, reason: '${c.start}–${c.end}');
      }
    });

    test('التصدير مع القص: الحد ينزاح مع المقاطع', () {
      final after = deleteSegment(null, _segs(), 2).segments;
      final req = ExportRequest(
          input: _input(), segments: after, tools: const VideoTools(trimStart: 1.0));
      final tl = req.timeline;
      expect(tl.cueAt(2.0)?.item.segment.part, 2); // 3.0 في الأصل
      expect(tl.cueAt(3.0), isNull); // 4.0 في الأصل: كان 50:28
    });

    test('التراجع ثم الإعادة: النص يعود ثم يختفي من جديد', () {
      final original = _segs();
      final deleted = deleteSegment(null, original, 2).segments;
      // التراجع = استعادة اللقطة السابقة (نفس آلية _checkpoint/_restore).
      expect(OverlayTimeline.build(original, videoDuration: 7).cueAt(4.5)?.item.segment.ayah, 28);
      expect(OverlayTimeline.build(deleted, videoDuration: 7).cueAt(4.5), isNull);
      // القائمة الأصلية لم تتغيّر بالحذف (لقطة التراجع سليمة).
      expect(original.length, 3);
      expect(original[1].holdUntil, isNull);
    });

    test('تغيير آية السابق بعد الحذف لا يعيد النص فوق وقت المحذوف', () {
      final after = deleteSegment(null, _segs(), 2).segments;
      final conv = convertToNonQuran(null, after, 1, userText: 'دعاء').segments;
      final tl = OverlayTimeline.build(conv, videoDuration: 7);
      expect(tl.cueAt(3.0)?.item.segment.userText, 'دعاء');
      expect(tl.cueAt(4.5), isNull);
    });

    test('الحفظ وإعادة الفتح: المحذوف لا يعود ولا يعود نص فوق وقته', () async {
      final dir = Directory.systemTemp.createTempSync('ayah_del');
      addTearDown(() => dir.deleteSync(recursive: true));
      final store = ProjectEditStore(File('${dir.path}/e.json'));
      final after = deleteSegment(null, _segs(), 2).segments;
      await store.save(after);
      final loaded = (await ProjectEditStore(File('${dir.path}/e.json')).load())!;
      expect(loaded.length, 2);
      expect(loaded[1].holdUntil, closeTo(3.6, 1e-9));
      expect(OverlayTimeline.build(loaded, videoDuration: 7).cueAt(4.5), isNull);
    });

    test('مقطع بلا حد (مشاريع قديمة): السلوك الأصلي كما هو', () {
      final j = _segs()[0].toJson();
      expect(j.containsKey('hold_until'), isFalse);
      expect(RecitationSegment.fromJson(j)!.holdUntil, isNull);
    });
  });
}
