// يوم 13 (طلب أنس 2026-12-11): مسارا الفيديو والصوت على الخط الزمني — نموذج
// الأجزاء (قص، تقسيم، حذف، سحب، حدود، ترحيل)، وأثره على خطة التصدير، ومقابض
// الخط الزمني وتحديد المسار.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_dub/editor/media_tracks.dart';
import 'package:quran_dub/editor/project_edit_store.dart';
import 'package:quran_dub/export/export_request.dart';
import 'package:quran_dub/export/video_tools.dart';
import 'package:quran_dub/pipeline/project_input.dart';
import 'package:quran_dub/pipeline/recitation_segment.dart';
import 'package:quran_dub/screens/widgets/editor_timeline.dart';

import '../export/fixtures.dart';

ProjectInput _input({String? ext, bool audio = true}) {
  final p = ProjectInput(
    videoPath: '/v.mp4',
    source: VideoSource.gallery,
    videoInfo: VideoInfo(
        width: 1080, height: 1920, rotationDegrees: 0, durationMs: 10000, fps: 30, hasAudioTrack: audio),
  );
  return ext == null ? p : p.withExternalAudio(ext);
}

void main() {
  group('نموذج الأجزاء', () {
    test('الافتراضي: جزء واحد يغطي المقطع كله', () {
      expect(normalizePieces(null, 10), [(0.0, 10.0)]);
      expect(const VideoTools().piecesOf(MediaTrack.originalAudio, 10), [(0.0, 10.0)]);
      expect(const VideoTools().piecesOf(MediaTrack.recitation, 10), [(0.0, 10.0)]);
    });

    test('التقسيم عند المؤشر ثم حذف جزء', () {
      final p = splitPieceAt([(0.0, 10.0)], 4)!;
      expect(p, [(0.0, 4.0), (4.0, 10.0)]);
      final q = splitPieceAt(p, 7)!;
      expect(q, [(0.0, 4.0), (4.0, 7.0), (7.0, 10.0)]);
      final r = deletePiece(q, 1);
      expect(r, [(0.0, 4.0), (7.0, 10.0)]);
      expect(keepsAt(r, 5), isFalse);
      expect(keepsAt(r, 3.9), isTrue);
      expect(keepsAt(r, 7.0), isTrue);
    });

    test('التقسيم يرفض الطرف القريب أو خارج الأجزاء', () {
      expect(splitPieceAt([(0.0, 10.0)], 0.1), isNull);
      expect(splitPieceAt([(0.0, 10.0)], 9.9), isNull);
      expect(splitPieceAt([(0.0, 4.0), (6.0, 10.0)], 5), isNull);
    });

    test('سحب الطرف: لا يتخطى الجار ولا الحدود، وحد أدنى للطول، والسحب للخلف يعيد', () {
      final p = [(0.0, 4.0), (6.0, 10.0)];
      expect(dragPieceEdge(p, 0, false, 8, 10)[0], (0.0, 6.0)); // لا يتخطى الجار
      expect(dragPieceEdge(p, 1, true, 9.9, 10)[1].$1, closeTo(10 - kMinTrackPiece, 1e-9));
      expect(dragPieceEdge(p, 0, true, -3, 10)[0].$1, 0.0);
      final cut = dragPieceEdge([(0.0, 10.0)], 0, true, 3, 10);
      expect(cut, [(3.0, 10.0)]);
      expect(dragPieceEdge(cut, 0, true, 0, 10), [(0.0, 10.0)]); // غير مدمِّر
    });

    test('على خط الناتج بعد قص الفيديو: إزاحة وقص', () {
      final out = piecesOnOutput([(0.0, 4.0), (7.0, 10.0)], 2, 8);
      expect(out, [(0.0, 2.0), (5.0, 6.0)]);
      expect(coversRange(out, 0, 6), isFalse);
      expect(coversRange([(0.0, 6.0)], 0, 6), isTrue);
    });

    test('ترحيل: مشروع قديم بلا أجزاء = الصوت كله، والتغطية الكاملة تُحفظ null', () {
      final old = VideoTools.fromJson({'trimStart': 1, 'darken': 0.2});
      expect(old.originalKeep, isNull);
      expect(old.recitationKeep, isNull);
      final full = const VideoTools(originalKeep: [(0.0, 10.0)]).normalized(10);
      expect(full.originalKeep, isNull);
      expect(full.isDefault, isTrue);
    });

    test('JSON ذهابًا وإيابًا', () {
      const t = VideoTools(originalKeep: [(0.0, 3.0), (5.0, 9.0)], recitationKeep: []);
      final back = VideoTools.fromJson(t.toJson());
      expect(back, t);
      expect(back.recitationKeep, isEmpty);
    });

    test('الحفظ مع المشروع وإعادة الفتح', () async {
      final dir = Directory.systemTemp.createTempSync('ayah_tracks');
      addTearDown(() => dir.deleteSync(recursive: true));
      final store = ProjectEditStore(File('${dir.path}/e.json'));
      const tools = VideoTools(trimStart: 1, originalKeep: [(1.0, 4.0), (6.0, 10.0)]);
      await store.save(referenceSegments(), tools: tools);
      final loaded = await ProjectEditStore(File('${dir.path}/e.json')).loadEdits();
      expect(loaded!.tools, tools);
    });
  });

  group('خطة التصدير = المعاينة', () {
    test('بدون حذف: لا معالجة إضافية للصوت (audioKeep فارغ)', () {
      final req = ExportRequest(input: _input(), segments: referenceSegments(), tools: const VideoTools());
      final plan = planForRequest(req, id: 'x', workDir: '/w', now: DateTime(2026));
      expect(plan.videoKeep, isNull);
      expect((plan.toJson()['audioKeep'] as Map), isEmpty);
    });

    test('حذف جزء من صوت المقطع + قص بداية الفيديو: الأجزاء على خط الناتج', () {
      final req = ExportRequest(
        input: _input(),
        segments: referenceSegments(),
        tools: const VideoTools(trimStart: 1, trimEnd: 9, originalKeep: [(0.0, 4.0), (6.0, 10.0)]),
      );
      final plan = planForRequest(req, id: 'x', workDir: '/w', now: DateTime(2026));
      expect(plan.durationSeconds, closeTo(8, 1e-9));
      expect(plan.videoKeep, [(0.0, 3.0), (5.0, 8.0)]);
      final keep = plan.toJson()['audioKeep'] as Map;
      expect(keep['video'], [
        [0, 3000],
        [5000, 8000]
      ]);
    });

    test('حذف كل أجزاء صوت التلاوة = مكتوم، والفيديو بصوته', () {
      final req = ExportRequest(
        input: _input(ext: '/r.m4a').withUseExternalAudio(true),
        segments: referenceSegments(),
        tools: const VideoTools(originalMuted: false, recitationKeep: []),
      );
      final plan = planForRequest(req, id: 'x', workDir: '/w', now: DateTime(2026));
      expect(plan.audio.kind, 'original');
      expect(plan.externalKeep, isNull);
    });

    test('جزء محذوف من صوت التلاوة في الدمج', () {
      final req = ExportRequest(
        input: _input(ext: '/r.m4a').withUseExternalAudio(true),
        segments: referenceSegments(),
        tools: const VideoTools(originalMuted: false, recitationKeep: [(0.0, 5.0)]),
      );
      final plan = planForRequest(req, id: 'x', workDir: '/w', now: DateTime(2026));
      expect(plan.audio.kind, 'mix');
      expect(plan.externalKeep, [(0.0, 5.0)]);
      expect(plan.videoKeep, isNull);
    });
  });

  group('الخط الزمني: مسارا الفيديو والصوت', () {
    Future<({List<(MediaTrack?, int?)> selects, List<(MediaTrack, int, bool, double)> drags, List<String> events})>
        pump(WidgetTester t, {MediaTrack? track, int? piece, bool two = true}) async {
      final selects = <(MediaTrack?, int?)>[];
      final drags = <(MediaTrack, int, bool, double)>[];
      final events = <String>[];
      await t.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(
              width: 400,
              child: EditorTimeline(
                segments: [
                  RecitationSegment(start: 1, end: 4, kind: SegmentKind.nonQuran, confidence: 1, userText: 'نص'),
                ],
                duration: 20,
                peaks: null,
                thumbs: const [],
                playhead: ValueNotifier<double>(5),
                selectedIndex: null,
                onScrubStart: () {},
                onScrub: (_) {},
                onScrubEnd: () {},
                onSelect: (_) => events.add('ayahSelect'),
                onHandleStart: (_, __) {},
                onDragHandle: (_, __, ___) {},
                onHandleEnd: () {},
                onAdd: () {},
                originalPieces: const [(0.0, 20.0)],
                recitationPieces: two ? const [(0.0, 6.0), (8.0, 20.0)] : null,
                selectedTrack: track,
                selectedPiece: piece,
                onSelectTrack: (tr, p) => selects.add((tr, p)),
                onTrackHandleStart: (tr, p, s) => events.add('ts${tr.name}$p$s'),
                onTrackHandleDrag: (tr, p, s, v) => drags.add((tr, p, s, v)),
                onTrackHandleEnd: () => events.add('tend'),
              ),
            ),
          ),
        ),
      ));
      await t.pump();
      return (selects: selects, drags: drags, events: events);
    }

    testWidgets('الكبسة على مسار الفيديو أو الصوت تحدده (والجزء تحت الإصبع)', (t) async {
      final r = await pump(t);
      final box = t.getTopLeft(find.byType(EditorTimeline));
      await t.tapAt(box + const Offset(200, TimelineMetrics.videoTop + 20));
      await t.tapAt(box + const Offset(200, TimelineMetrics.audioTop + 12));
      // السهم عند 5ث بالنص، والتلاوة محذوف منها 6–8: نضغط عند ~8.5ث.
      const pps = 400 / 7 * 0.9;
      await t.tapAt(box + const Offset(200 + 3.5 * pps, TimelineMetrics.audio2Top + 12));
      expect(r.selects, [
        (MediaTrack.video, 0),
        (MediaTrack.originalAudio, 0),
        (MediaTrack.recitation, 1),
      ]);
      expect(r.events, isNot(contains('ayahSelect')));
    });

    testWidgets('ارتفاع الخط الزمني: مسار صوت ثانٍ فقط مع ملف تلاوة منفصل', (t) async {
      await pump(t, two: false);
      expect(t.getSize(find.byType(EditorTimeline)).height, TimelineMetrics.height);
      await pump(t, two: true);
      expect(t.getSize(find.byType(EditorTimeline)).height, TimelineMetrics.heightTwoAudio);
    });

    testWidgets('سحب مقبض بداية جزء التلاوة الثاني يبلّغ المسار والجزء والثواني', (t) async {
      final r = await pump(t, track: MediaTrack.recitation, piece: 1);
      final box = t.getTopLeft(find.byType(EditorTimeline));
      final h = find.byKey(const ValueKey('track-handle-recitation-s'));
      expect(h, findsOneWidget);
      final g = await t.startGesture(t.getCenter(h));
      await g.moveBy(const Offset(-20, 0));
      await g.moveBy(const Offset(-20, 0));
      await g.up();
      await t.pump();
      expect(box, isNotNull);
      expect(r.events, contains('tsrecitation1true'));
      expect(r.drags, isNotEmpty);
      expect(r.drags.last.$1, MediaTrack.recitation);
      expect(r.drags.last.$2, 1);
      expect(r.drags.last.$3, isTrue);
      expect(r.drags.last.$4, lessThan(8));
      expect(r.events, contains('tend'));
    });

    testWidgets('مقبض نهاية مسار الفيديو', (t) async {
      final r = await pump(t, track: MediaTrack.video, piece: 0);
      final h = find.byKey(const ValueKey('track-handle-video-e'));
      expect(h, findsOneWidget);
      // نهاية الفيديو (20ث) خارج الشاشة: نكتفي بوجود المقبض ومقبض البداية.
      expect(find.byKey(const ValueKey('track-handle-video-s')), findsOneWidget);
      expect(r.drags, isEmpty);
    });
  });
}
