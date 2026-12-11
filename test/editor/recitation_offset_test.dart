// يوم 14 (المرحَّل من يوم 13): إزاحة شريط صوت التلاوة كاملًا بالزمن. النموذج
// (أجزاء التلاوة بزمن الملف)، إزاحة الآيات معه، والخطة التي يقرؤها التصدير.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_dub/editor/media_tracks.dart';
import 'package:quran_dub/export/export_request.dart';
import 'package:quran_dub/export/video_tools.dart';
import 'package:quran_dub/overlay/overlay_timeline.dart';
import 'package:quran_dub/pipeline/project_input.dart';

import '../export/fixtures.dart';

ProjectInput _input() => ProjectInput(
      videoPath: '/v.mp4',
      source: VideoSource.gallery,
      videoInfo: const VideoInfo(
          width: 1080, height: 1920, rotationDegrees: 0, durationMs: 10000, fps: 30, hasAudioTrack: true),
    ).withExternalAudio('/r.m4a');

void main() {
  const d = 10.0;

  group('أجزاء التلاوة مع الإزاحة', () {
    test('إزاحة موجبة: صمت قبل أول الملف، والباقي مسموع', () {
      const t = VideoTools(recitationOffset: 2);
      expect(t.piecesOf(MediaTrack.recitation, d), [(2.0, 10.0)]);
      // مسار صوت الفيديو لا يتأثر.
      expect(t.piecesOf(MediaTrack.originalAudio, d), [(0.0, 10.0)]);
    });

    test('إزاحة سالبة: يبدأ من وسط الملف ويغطي الفيديو كله', () {
      const t = VideoTools(recitationOffset: -3);
      expect(t.piecesOf(MediaTrack.recitation, d), [(0.0, 10.0)]);
    });

    test('الأجزاء المحذوفة تتحرك مع الصوت', () {
      final t = const VideoTools()
          .withRecitationPieces([(0.0, 4.0), (5.0, 10.0)], d)
          .withRecitationOffset(1.5, d)
          .normalized(d);
      expect(t.piecesOf(MediaTrack.recitation, d), [(1.5, 5.5), (6.5, 10.0)]);
    });

    test('غير مدمِّرة: إزاحة ثم رجوع = كما كانت', () {
      final base = const VideoTools().withRecitationPieces([(0.0, 3.0), (4.0, 10.0)], d).normalized(d);
      final back = base.withRecitationOffset(-2, d).withRecitationOffset(0, d).normalized(d);
      expect(back.piecesOf(MediaTrack.recitation, d), base.piecesOf(MediaTrack.recitation, d));
      // الجزء الأخير صار "إلى آخر الملف"، فإزاحة للخلف لا تترك صمتًا في آخر الفيديو.
      final neg = base.withRecitationOffset(-2, d).normalized(d);
      expect(neg.piecesOf(MediaTrack.recitation, d), [(0.0, 1.0), (2.0, 10.0)]);
    });

    test('تعديل الأجزاء وهو مزاح يحفظ المخفي خارج الفيديو', () {
      // الملف: [0,1] محفوظ، [1,1.5] محذوف، والباقي محفوظ. إزاحة −2 تخفي أول ثانيتين.
      var t = const VideoTools(recitationKeep: [(0.0, 1.0), (1.5, kOpenEnd)], recitationOffset: -2);
      expect(t.piecesOf(MediaTrack.recitation, d), [(0.0, 10.0)]);
      // حذف [4,5] على خط الفيديو.
      t = t.withRecitationPieces([(0.0, 4.0), (5.0, 10.0)], d).normalized(d);
      expect(t.recitationKeep, [(0.0, 1.0), (1.5, 6.0), (7.0, kOpenEnd)]);
      // رجوع الإزاحة لـ 0: المحذوف القديم [1,1.5] ما زال محذوفًا.
      final z = t.withRecitationOffset(0, d).normalized(d);
      expect(z.piecesOf(MediaTrack.recitation, d), [(0.0, 1.0), (1.5, 6.0), (7.0, 10.0)]);
    });

    test('المشاريع القديمة (أجزاء بلا إزاحة) كما هي', () {
      const t = VideoTools(recitationKeep: [(0.0, 4.0), (5.0, 10.0)]);
      expect(t.piecesOf(MediaTrack.recitation, d), [(0.0, 4.0), (5.0, 10.0)]);
      expect(t.normalized(d).recitationOffset, 0);
    });

    test('الحفظ والتحميل وحدود الإزاحة', () {
      const t = VideoTools(recitationOffset: 1.234);
      final j = t.toJson();
      expect(j['recitationOffset'], 1.234);
      expect(VideoTools.fromJson(j), t);
      expect(const VideoTools().toJson().containsKey('recitationOffset'), isFalse);
      expect(const VideoTools(recitationOffset: 1).isDefault, isFalse);
      // لا تتجاوز آخر الفيديو.
      expect(const VideoTools(recitationOffset: 50).normalized(d).recitationOffset, closeTo(9.7, 1e-9));
    });
  });

  group('الآيات تتحرك مع الصوت', () {
    test('shiftSegments تزيح البداية والنهاية وحدّ العرض', () {
      final segs = referenceSegments();
      final s = shiftSegments([segs[0].copyWith(holdUntil: 5)], 1.5);
      expect(s.first.start, closeTo(segs[0].start + 1.5, 1e-9));
      expect(s.first.end, closeTo(segs[0].end + 1.5, 1e-9));
      expect(s.first.holdUntil, closeTo(6.5, 1e-9));
      expect(shiftSegments(segs, 0), same(segs));
    });

    test('آية قبل أول الفيديو بعد الإزاحة للخلف تُقصّ عند 0', () {
      final segs = shiftSegments(referenceSegments(), -1.0);
      final out = trimSegments(segs, 0, double.infinity);
      expect(out.length, segs.length);
      expect(out.every((s) => s.start >= 0), isTrue);
      final tl = OverlayTimeline.build(out, videoDuration: d);
      expect(tl.items.every((i) => i.start >= 0), isTrue);
    });
  });

  group('خطة التصدير', () {
    test('الإزاحة تصل plan.json والأجزاء على خط الناتج', () {
      final req = ExportRequest(
        input: _input(),
        segments: referenceSegments(),
        tools: const VideoTools(originalMuted: true, trimStart: 0.5, recitationOffset: 1.5),
      );
      final plan = planForRequest(req, id: 'x', workDir: '/w', now: DateTime(2026, 12, 11));
      final j = plan.toJson();
      expect(j['externalOffsetMs'], 1500);
      // الملف يبدأ عند 1.5 على خط الفيديو = 1.0 على خط الناتج (بعد قص 0.5).
      expect(plan.externalKeep, [(1.0, 9.5)]);
    });

    test('بلا إزاحة: 0 ولا أجزاء إضافية', () {
      final req = ExportRequest(
          input: _input(), segments: referenceSegments(), tools: const VideoTools(originalMuted: true));
      final plan = planForRequest(req, id: 'x', workDir: '/w', now: DateTime(2026, 12, 11));
      expect(plan.toJson()['externalOffsetMs'], 0);
      expect(plan.externalKeep, isNull);
    });

    test('إزاحة تخرج الملف كله من الفيديو = التلاوة مكتومة', () {
      // ملف مزاح لآخر الفيديو وقص قبل ذلك: لا شيء مسموع من التلاوة.
      final req = ExportRequest(
          input: _input(),
          segments: referenceSegments(),
          tools: const VideoTools(originalMuted: true, trimEnd: 5, recitationOffset: 8));
      final plan = planForRequest(req, id: 'x', workDir: '/w', now: DateTime(2026, 12, 11));
      expect(plan.audio.externalGain, 0);
    });
  });
}

