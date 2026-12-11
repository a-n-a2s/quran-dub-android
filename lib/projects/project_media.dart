// يوم 13: نسخ فيديو المشروع (وملف التلاوة المنفصل) إلى مجلد المشروع داخل مساحة
// التطبيق. قبل ذلك كان المشروع يعتمد على مسار الملف الأصلي (غالبًا نسخة في cache
// التطبيق قد يحذفها النظام)، فيضيع المشروع.
//
// - الملف الموجود في cache التطبيق يُنقل (rename: فوري وبلا مساحة إضافية)،
//   وغيره يُنسخ بعد فحص المساحة الفارغة.
// - القص على الخط الزمني غير مدمِّر، فالملف المنسوخ هو الأصل الكامل.
// - ملف تعديلات المحرر مربوط باسم مسار الفيديو (`projectEditFileName`)، فينقله
//   [migrateEditFile] إلى الاسم الجديد كي لا تضيع التعديلات.
// جزء صافٍ بلا Flutter، مختبر في test/projects/project_media_test.dart.
import 'dart:io';

import '../editor/project_edit_store.dart';

/// هامش أمان فوق حجم الملفات عند فحص المساحة.
const int kMediaSpaceMargin = 20 * 1024 * 1024;

class NotEnoughSpaceException implements Exception {
  final int neededBytes;
  final int freeBytes;
  const NotEnoughSpaceException(this.neededBytes, this.freeBytes);
  @override
  String toString() => 'NotEnoughSpaceException($neededBytes > $freeBytes)';
}

class ProjectMediaPaths {
  final String video;
  final String? audio;
  const ProjectMediaPaths(this.video, this.audio);
}

/// هل الملف داخل [dir] أصلًا؟
bool isInside(String path, Directory dir) {
  final d = dir.absolute.path.endsWith('/') ? dir.absolute.path : '${dir.absolute.path}/';
  return File(path).absolute.path.startsWith(d);
}

String _ext(String path) {
  final name = path.split('/').last;
  final i = name.lastIndexOf('.');
  if (i <= 0 || name.length - i > 6) return '';
  return name.substring(i).toLowerCase();
}

/// ينقل/ينسخ [video] و[audio] إلى [mediaDir] ويعيد المسارات الجديدة. الملفات
/// الموجودة فيه أصلًا تبقى. [freeBytes] تعيد المساحة الفارغة (‎-1 = غير معروفة)،
/// و[movable] تقرّر إن كان الملف يُنقل بدل النسخ (ملفات cache التطبيق).
/// يرمي [NotEnoughSpaceException] قبل أي نسخ إن لم تكفِ المساحة.
Future<ProjectMediaPaths> importProjectMedia({
  required Directory mediaDir,
  required String video,
  String? audio,
  Future<int> Function(String dir)? freeBytes,
  bool Function(String path)? movable,
}) async {
  bool canMove(String p) => movable?.call(p) ?? false;
  final jobs = <(String, String)>[]; // (المصدر، الوجهة)
  String target(String src, String base) =>
      isInside(src, mediaDir) ? src : '${mediaDir.path}/$base${_ext(src)}';
  final v = target(video, 'video');
  if (v != video) jobs.add((video, v));
  String? a;
  if (audio != null) {
    a = target(audio, 'recitation');
    if (a != audio) jobs.add((audio, a));
  }
  if (jobs.isEmpty) return ProjectMediaPaths(v, a);

  var need = 0;
  for (final (src, _) in jobs) {
    if (!canMove(src)) need += await File(src).length();
  }
  await mediaDir.create(recursive: true);
  if (need > 0 && freeBytes != null) {
    final free = await freeBytes(mediaDir.path);
    if (free >= 0 && free < need + kMediaSpaceMargin) {
      throw NotEnoughSpaceException(need + kMediaSpaceMargin, free);
    }
  }
  for (final (src, dst) in jobs) {
    if (canMove(src)) {
      try {
        await File(src).rename(dst);
        continue;
      } catch (_) {
        // نظام ملفات مختلف: ننسخ.
      }
    }
    final tmp = '$dst.part';
    await File(src).copy(tmp);
    await File(tmp).rename(dst);
  }
  return ProjectMediaPaths(v, a);
}

/// ينقل ملف تعديلات المحرر من اسم مسار الفيديو القديم إلى الجديد (إن لم يوجد
/// ملف بالاسم الجديد).
Future<void> migrateEditFile(Directory supportDir, String oldVideo, String newVideo) async {
  if (oldVideo == newVideo) return;
  final from = File('${supportDir.path}/${projectEditFileName(oldVideo)}');
  final to = File('${supportDir.path}/${projectEditFileName(newVideo)}');
  try {
    if (await from.exists() && !await to.exists()) await from.rename(to.path);
  } catch (_) {}
}

/// الحجم الكلي لملفات [dir] (بايت)، أو 0 إن لم يوجد.
Future<int> dirBytes(Directory dir) async {
  var total = 0;
  try {
    if (!await dir.exists()) return 0;
    await for (final e in dir.list(recursive: true, followLinks: false)) {
      if (e is File) total += await e.length();
    }
  } catch (_) {}
  return total;
}
