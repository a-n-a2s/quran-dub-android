// بوابة كود الدخول لميزة "النسخ التلقائي لآيات القرآن" — نسخة تجريبية غير
// معتمدة لتوزيعها على عدد محدود من الأصدقاء، وليست جزءًا دائمًا من الخطة.
//
// التحقق من الكود يتم على خادم صغير (server/worker.js): كل كود يرتبط بأول
// جهاز يستخدمه ويُرفض على أي جهاز آخر. الأكواد نفسها وتجزئاتها غير موجودة في
// التطبيق. معرّف الجهاز عشوائي يُنشأ أول مرة ويُحفظ محليًا، فحذف التطبيق =
// معرّف جديد = يفقد المستخدم الكود (الخادم يراه جهازًا آخر).

import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// عنوان خادم الأكواد (Cloudflare Worker). يُستبدل بعد نشر الخادم.
const String kAccessServerUrl = 'https://gentle-violet-8b53.admar9112008.workers.dev';

enum AccessResult { ok, invalid, used, network }

/// ينظّف الإدخال (يحذف المسافات والرموز، ويحوّل لحروف كابيتال) قبل الإرسال،
/// عشان لصق كود فيه مسافة أو شرطة بالغلط ما يفشّل التحقق.
String normalizeAccessCode(String raw) =>
    raw.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

/// يرسل [raw] مع [deviceId] للخادم ويرجع النتيجة.
Future<AccessResult> redeemAccessCode(String raw, String deviceId) async {
  final code = normalizeAccessCode(raw);
  if (code.isEmpty) return AccessResult.invalid;
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
  try {
    final req = await client.postUrl(Uri.parse(kAccessServerUrl));
    req.headers.contentType = ContentType.json;
    req.add(utf8.encode(jsonEncode({'code': code, 'device': deviceId})));
    final res = await req.close().timeout(const Duration(seconds: 15));
    await res.drain<void>();
    switch (res.statusCode) {
      case 200:
        return AccessResult.ok;
      case 409:
        return AccessResult.used;
      case 400:
      case 403:
        return AccessResult.invalid;
      default:
        return AccessResult.network;
    }
  } catch (_) {
    return AccessResult.network;
  } finally {
    client.close(force: true);
  }
}
