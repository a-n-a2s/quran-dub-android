// يوم 13: عدّاد دقائق التصدير (مؤقت لحد يوم 16). المواصفات القسم 7: التحليل
// والمعاينة مجانًا، والذي يُحسب هو التصدير الفعلي فقط.
//
// **عدّاد عرض فقط**: لا يمنح دقائق ولا يمنع تصديرًا من قرار الجهاز وحده؛ الرصيد
// الحقيقي يتحقق منه الخادم يوم 16–17 (Firestore + Google Play). لا حد لعدد
// المشاريع (قرار 2026-12-01).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// الحالة: الشهر الحالي ("2026-12") والثواني المصدّرة فيه، ومعرّفات التصديرات
/// المحسوبة (كي لا يُحسب التصدير الواحد مرتين).
class ExportMinutes {
  final String month;
  final double seconds;
  final List<String> ids;
  const ExportMinutes(this.month, this.seconds, this.ids);

  static String monthOf(DateTime t) => '${t.year}-${t.month.toString().padLeft(2, '0')}';

  double get minutes => seconds / 60;

  /// إضافة تصدير [id] مدته [secs] في لحظة [now] (شهر جديد = يبدأ من صفر).
  ExportMinutes add(String id, double secs, DateTime now) {
    final m = monthOf(now);
    final base = m == month ? this : ExportMinutes(m, 0, const []);
    if (secs <= 0 || base.ids.contains(id)) return base;
    final ids = [...base.ids, id];
    return ExportMinutes(m, base.seconds + secs, ids.length > 200 ? ids.sublist(ids.length - 200) : ids);
  }

  /// القيمة كما تُعرض في [now] (شهر انتهى = صفر).
  ExportMinutes at(DateTime now) => monthOf(now) == month ? this : ExportMinutes(monthOf(now), 0, const []);

  Map<String, Object?> toJson() => {'v': 1, 'month': month, 'seconds': seconds, 'ids': ids};

  static ExportMinutes fromJson(Object? j, DateTime now) {
    if (j is Map && j['month'] is String && j['seconds'] is num) {
      return ExportMinutes(j['month'] as String, (j['seconds'] as num).toDouble(),
          [for (final e in (j['ids'] as List? ?? const [])) if (e is String) e]).at(now);
    }
    return ExportMinutes(monthOf(now), 0, const []);
  }
}

/// المخزن المحلي (ملف JSON بكتابة آمنة) + قيمة تتابعها الواجهة.
class ExportMinutesStore {
  final File file;
  final DateTime Function() clock;
  final ValueNotifier<ExportMinutes> value;

  ExportMinutesStore(this.file, {DateTime Function()? clock})
      : clock = clock ?? DateTime.now,
        value = ValueNotifier(ExportMinutes(ExportMinutes.monthOf((clock ?? DateTime.now)()), 0, const []));

  Future<void> load() async {
    try {
      if (await file.exists()) {
        value.value = ExportMinutes.fromJson(jsonDecode(await file.readAsString()), clock());
      }
    } catch (_) {
      // ملف تالف = صفر، بلا انهيار.
    }
  }

  Future<void> record(String id, double seconds) async {
    value.value = value.value.add(id, seconds, clock());
    try {
      await file.parent.create(recursive: true);
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(jsonEncode(value.value.toJson()), flush: true);
      await tmp.rename(file.path);
    } catch (_) {}
  }
}
