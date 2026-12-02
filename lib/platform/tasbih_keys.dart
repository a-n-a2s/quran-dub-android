// أزرار الصوت بأندرويد تزيد عدّ المسبحة (طلب أنس 2026-12-02). قناة `com.ayahstudio.app/tasbih`
// بـ MainActivity.kt: عند التفعيل يعترض النظام زرّي رفع الصوت وخفضه ويرسل `volume` لكل ضغطة.
// تفشل بصمت بالاختبارات وعلى الأجهزة غير المدعومة.
import 'package:flutter/services.dart';

class TasbihKeys {
  TasbihKeys._();
  static const _ch = MethodChannel('com.ayahstudio.app/tasbih');
  static void Function()? _onVolume;

  /// يفعّل اعتراض أزرار الصوت ويستدعي [onVolume] مع كل ضغطة.
  static Future<void> enable(void Function() onVolume) async {
    _onVolume = onVolume;
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'volume') _onVolume?.call();
    });
    try {
      await _ch.invokeMethod<void>('setEnabled', {'enabled': true});
    } catch (_) {}
  }

  static Future<void> disable() async {
    _onVolume = null;
    try {
      await _ch.invokeMethod<void>('setEnabled', {'enabled': false});
    } catch (_) {}
  }
}
