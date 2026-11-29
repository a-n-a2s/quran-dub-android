// مشاركة نص (يوم 11، "مصحفي": مشاركة الآية) بقائمة المشاركة تبع الجوال، بدون
// مكتبة خارجية (قناة `com.ayahstudio.app/share` بـ MainActivity.kt).
import 'package:flutter/services.dart';
import '../l10n/strings.dart';

class TextShare {
  TextShare._();
  static const _ch = MethodChannel('com.ayahstudio.app/share');

  /// بيرجع false لو ما زبطت (ما في تطبيق، أو بالاختبارات).
  static Future<bool> share(String text, {String? title}) async {
    try {
      return await _ch.invokeMethod<bool>(
              'text', {'text': text, 'title': title ?? trNow('share.ayah')}) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// يفتح رابطًا خارج التطبيق. يرجع false إذا تعذّر.
  static Future<bool> openUrl(String url) async {
    try {
      return await _ch.invokeMethod<bool>('openUrl', {'url': url}) ?? false;
    } catch (_) {
      return false;
    }
  }
}
