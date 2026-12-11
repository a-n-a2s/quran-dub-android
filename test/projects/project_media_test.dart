// يوم 13: نسخ فيديو المشروع (وملف التلاوة) إلى مجلده، والترحيل، والحذف.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_dub/editor/project_edit_store.dart';
import 'package:quran_dub/projects/project_media.dart';
import 'package:quran_dub/projects/recent_projects.dart';

void main() {
  late Directory root;
  setUp(() => root = Directory.systemTemp.createTempSync('ayah_media'));
  tearDown(() => root.deleteSync(recursive: true));

  File make(String rel, int bytes) =>
      File('${root.path}/$rel')..createSync(recursive: true)..writeAsBytesSync(List.filled(bytes, 7));

  test('نسخ الفيديو وملف التلاوة إلى مجلد المشروع (الأصل يبقى)', () async {
    final v = make('gallery/IMG_1.mp4', 1000);
    final a = make('gallery/rec.m4a', 500);
    final media = Directory('${root.path}/projects/media/p1');
    final out = await importProjectMedia(mediaDir: media, video: v.path, audio: a.path);
    expect(out.video, '${media.path}/video.mp4');
    expect(out.audio, '${media.path}/recitation.m4a');
    expect(File(out.video).lengthSync(), 1000);
    expect(v.existsSync(), isTrue);
    // مرة ثانية: الملفات داخل المجلد أصلًا → كما هي.
    final again = await importProjectMedia(mediaDir: media, video: out.video, audio: out.audio);
    expect(again.video, out.video);
  });

  test('ملف cache يُنقل بلا نسخ', () async {
    final v = make('cache/picked_9.mp4', 800);
    final media = Directory('${root.path}/projects/media/p2');
    final out = await importProjectMedia(
        mediaDir: media, video: v.path, movable: (p) => p.contains('/cache/'), freeBytes: (_) async => 0);
    expect(File(out.video).existsSync(), isTrue);
    expect(v.existsSync(), isFalse); // نُقل
  });

  test('المساحة لا تكفي: استثناء قبل أي نسخ', () async {
    final v = make('gallery/big.mp4', 4000);
    final media = Directory('${root.path}/projects/media/p3');
    await expectLater(
      importProjectMedia(mediaDir: media, video: v.path, freeBytes: (_) async => 1000),
      throwsA(isA<NotEnoughSpaceException>()),
    );
    expect(File('${media.path}/video.mp4').existsSync(), isFalse);
  });

  test('ترحيل ملف تعديلات المحرر إلى اسم المسار الجديد', () async {
    final old = File('${root.path}/${projectEditFileName('/cache/a.mp4')}')..writeAsStringSync('{}');
    await migrateEditFile(root, '/cache/a.mp4', '/x/projects/media/p/video.mp4');
    expect(old.existsSync(), isFalse);
    expect(File('${root.path}/${projectEditFileName('/x/projects/media/p/video.mp4')}').existsSync(), isTrue);
  });

  test('حذف المشروع يحذف مجلد ملفاته، والمساحة المستعملة', () async {
    final store = RecentProjectsStore(Directory('${root.path}/projects'));
    final v = make('gallery/v.mp4', 1234);
    final media = store.mediaDirFor('p9');
    final out = await importProjectMedia(mediaDir: media, video: v.path);
    await store.upsert(RecentProject(
      id: 'p9',
      videoPath: out.video,
      title: 't',
      subtitle: 's',
      ayahCount: 1,
      durationSeconds: 5,
      width: 1080,
      height: 1920,
      updatedAt: DateTime(2026),
      surahs: const [50],
      firstAyah: 27,
      lastAyah: 30,
    ));
    expect(await dirBytes(store.mediaRoot), 1234);
    await store.touch('p9');
    final touched = (await store.list()).single;
    expect(touched.surahs, [50]); // touch لم يعد يُسقط السور
    await store.updatePaths('p9', video: '/new/video.mp4');
    expect((await store.list()).single.videoPath, '/new/video.mp4');
    await store.remove('p9');
    expect(media.existsSync(), isFalse);
    expect(await dirBytes(store.mediaRoot), 0);
  });
}
