// تنبيه الختمة اليومي (طلب أنس 2026-12-02): جدولة إشعار يومي بنظام التنبيهات
// بأندرويد عبر قناة `com.ayahstudio.app/reminders` (KhatmaReminders.kt)، بلا مكتبة.
// تفشل بصمت بالاختبارات وعلى الأجهزة غير المدعومة.
import 'package:flutter/services.dart';

class KhatmaReminders {
  KhatmaReminders._();
  static const _ch = MethodChannel('com.ayahstudio.app/reminders');

  /// يجدول إشعارًا يوميًا الساعة [minutes] (دقائق بعد منتصف الليل) حتى نهاية [lastDay].
  static Future<bool> schedule({
    required int id,
    required int minutes,
    required DateTime lastDay,
    required String title,
    required String body,
    required String channelName,
  }) async {
    try {
      final endOfLast = DateTime(lastDay.year, lastDay.month, lastDay.day, 23, 59, 59);
      return await _ch.invokeMethod<bool>('schedule', {
            'id': id,
            'hour': minutes ~/ 60,
            'minute': minutes % 60,
            'endMillis': endOfLast.millisecondsSinceEpoch,
            'title': title,
            'body': body,
            'channelName': channelName,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> cancel(int id) async {
    try {
      await _ch.invokeMethod<void>('cancel', {'id': id});
    } catch (_) {}
  }
}
