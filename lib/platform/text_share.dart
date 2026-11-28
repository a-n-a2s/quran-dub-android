// مشاركة نص (يوم 11، "مصحفي": مشاركة الآية) بقائمة المشاركة تبع الجوال، بدون
// مكتبة خارجية (قناة `com.ayahstudio.app/share` بـ MainActivity.kt).
import 'package:flutter/services.dart';

class TextShare {
  TextShare._();
  static const _ch = MethodChannel('com.ayahstudio.app/share');

  /// بيرجع false لو ما زبطت (ما في تطبيق، أو بالاختبارات).
  static Future<bool> share(String text, {String title = 'مشاركة الآية'}) async {
    try {
      return await _ch.invokeMethod<bool>('text', {'text': text, 'title': title}) ?? false;
    } catch (_) {
      return false;
    }
  }
}
