// إعدادات الواجهة البسيطة (الوضع الليلي/النهاري) + مكان تخزين المشاريع
// الأخيرة. ملف JSON صغير بمجلد التطبيق (بدون مكتبة خارجية).
import 'dart:convert';
import 'dart:io';
import 'dart:math' show Random;
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../l10n/app_lang.dart';
import '../minutes/export_minutes.dart';
import '../profile/user_profile.dart';
import '../projects/recent_projects.dart';

class AppSettings {
  AppSettings._();

  /// الوضع الليلي (الافتراضي) أو النهاري.
  static final ValueNotifier<bool> dark = ValueNotifier<bool>(true);

  /// لغة الواجهة (يوم 12). null = لم يختر المستخدم بعد → لغة الجهاز لو كانت
  /// وحدة من الأربع، وإلا العربية ([effectiveLang]).
  static final ValueNotifier<AppLang?> lang = ValueNotifier<AppLang?>(null);

  /// اللغة الفعلية الآن.
  static AppLang get effectiveLang =>
      lang.value ?? AppLang.fromDevice(PlatformDispatcher.instance.locales);

  /// آخر لغة ترجمة اختارها المستخدم بـ"مصحفي" (يوم 12): en/id/ms.
  static final ValueNotifier<String> mushafTranslationLang = ValueNotifier<String>('');

  /// حجم خط "مصحفي" الذي اختاره القارئ بزرّي التكبير والتصغير، لكل اتجاه على حدة.
  /// 0 = الصفحة كاملة (الحجم المحسوب لتتسع الصفحة). بالعرض الافتراضي حجم مقروء
  /// (لأن الصفحة كاملة بالعرض صغيرة جدًا)، وبالطول الصفحة كاملة.
  static final ValueNotifier<double> mushafZoomPortrait = ValueNotifier<double>(0);
  static final ValueNotifier<double> mushafZoomLandscape = ValueNotifier<double>(kMushafLandscapeDefault);
  static const double kMushafLandscapeDefault = 25;

  static ValueNotifier<double> mushafZoom({required bool landscape}) =>
      landscape ? mushafZoomLandscape : mushafZoomPortrait;

  static Future<void> setMushafZoom(double v, {required bool landscape}) async {
    mushafZoom(landscape: landscape).value = v;
    await _persist();
  }

  static Future<void> setMushafTranslationLang(String l) async {
    mushafTranslationLang.value = l;
    await _persist();
  }

  /// فتح ميزة "النسخ التلقائي لآيات القرآن" بكود دخول (نسخة الأصدقاء رقم 2):
  /// false لحد ما يتحقق كود صحيح على هذا الجهاز. محلي بس — حذف التطبيق
  /// يرجّعه false (lib/access/auto_access.dart).
  static final ValueNotifier<bool> autoUnlocked = ValueNotifier<bool>(false);

  /// معرّف عشوائي لهذا التثبيت (يُنشأ أول مرة ويُحذف مع التطبيق).
  static String _deviceId = '';

  static Future<String> deviceId() async {
    if (_deviceId.isEmpty) {
      final r = Random.secure();
      _deviceId = List.generate(32, (_) => r.nextInt(16).toRadixString(16)).join();
      await _persist();
    }
    return _deviceId;
  }

  static Future<void> setAutoUnlocked(bool v) async {
    autoUnlocked.value = v;
    await _persist();
  }

  /// يوم 14: آخر دقة تصدير اختارها المستخدم (أقصر ضلع). null = أعلى المتاح.
  static final ValueNotifier<int?> exportShortSide = ValueNotifier<int?>(null);

  static Future<void> setExportShortSide(int v) async {
    exportShortSide.value = v;
    await _persist();
  }

  static Future<void> setLang(AppLang l) async {
    lang.value = l;
    await _persist();
  }

  /// بيتغيّر كل ما تغيّرت قائمة المشاريع (الرئيسية والمشاريع بيسمعوه).
  static final ValueNotifier<int> projectsRevision = ValueNotifier<int>(0);

  static Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/ui_settings.json');
  }

  /// ملف المستخدم (الاسم والعمر، يوم 11). null = لسا ما سجّل → شاشة الترحيب.
  static final ValueNotifier<UserProfile?> profile = ValueNotifier<UserProfile?>(null);

  static UserProfileStore? _profileStore;

  /// للاختبارات: مخزن بمجلد مؤقت.
  @visibleForTesting
  static set profileStoreForTest(UserProfileStore? s) => _profileStore = s;

  static Future<UserProfileStore> _profiles() async {
    final s = _profileStore;
    if (s != null) return s;
    final dir = await getApplicationSupportDirectory();
    return _profileStore = UserProfileStore(File('${dir.path}/user_profile.json'));
  }

  /// حفظ الملف (أول تسجيل أو تعديل من الإعدادات). محلي بس.
  static Future<void> saveProfile(UserProfile p) async {
    profile.value = p;
    try {
      await (await _profiles()).save(p);
    } catch (_) {}
  }

  static Future<void> load() async {
    try {
      profile.value = await (await _profiles()).load();
    } catch (_) {}
    try {
      final f = await _file();
      if (!await f.exists()) return;
      final j = jsonDecode(await f.readAsString());
      if (j is Map && j['dark'] is bool) dark.value = j['dark'] as bool;
      if (j is Map) lang.value = AppLang.fromCode(j['lang'] as String?);
      if (j is Map && j['mushafTr'] is String) mushafTranslationLang.value = j['mushafTr'] as String;
      if (j is Map && j['mushafZoomP'] is num) mushafZoomPortrait.value = (j['mushafZoomP'] as num).toDouble();
      if (j is Map && j['mushafZoomL'] is num) mushafZoomLandscape.value = (j['mushafZoomL'] as num).toDouble();
      if (j is Map && j['exportQ'] is int) exportShortSide.value = j['exportQ'] as int;
      if (j is Map && j['deviceId'] is String) _deviceId = j['deviceId'] as String;
      if (j is Map && j['autoUnlocked'] is bool) autoUnlocked.value = j['autoUnlocked'] as bool;
    } catch (_) {
      // ملف تالف: الافتراضي.
    }
  }

  static Future<void> setDark(bool v) async {
    dark.value = v;
    await _persist();
  }

  static Future<void> _persist() async {
    try {
      final f = await _file();
      await f.writeAsString(
          jsonEncode({
            'dark': dark.value,
            if (lang.value != null) 'lang': lang.value!.code,
            if (mushafTranslationLang.value.isNotEmpty) 'mushafTr': mushafTranslationLang.value,
            'mushafZoomP': mushafZoomPortrait.value,
            'mushafZoomL': mushafZoomLandscape.value,
            if (exportShortSide.value != null) 'exportQ': exportShortSide.value,
            'autoUnlocked': autoUnlocked.value,
            if (_deviceId.isNotEmpty) 'deviceId': _deviceId,
          }),
          flush: true);
    } catch (_) {}
  }

  static RecentProjectsStore? _store;

  /// للاختبارات (لقطات الشاشات): مخزن بمجلد مؤقت بدل path_provider.
  @visibleForTesting
  static set storeForTest(RecentProjectsStore? s) => _store = s;

  static Future<RecentProjectsStore> projects() async {
    final s = _store;
    if (s != null) return s;
    final dir = await getApplicationSupportDirectory();
    return _store = RecentProjectsStore(Directory('${dir.path}/projects'));
  }

  static void projectsChanged() => projectsRevision.value++;

  // ───── يوم 13: عدّاد دقائق التصدير (محلي ومؤقت لحد يوم 16) ─────
  static ExportMinutesStore? _minutes;
  static Future<ExportMinutesStore>? _minutesLoading;

  @visibleForTesting
  static set minutesStoreForTest(ExportMinutesStore? s) {
    _minutes = s;
    _minutesLoading = s == null ? null : Future.value(s);
  }

  static Future<ExportMinutesStore> minutes() => _minutesLoading ??= () async {
        final dir = await getApplicationSupportDirectory();
        final st = ExportMinutesStore(File('${dir.path}/export_minutes.json'));
        await st.load();
        return _minutes = st;
      }();

  /// تسجيل تصدير ناجح (المعرّف يمنع الحساب مرتين).
  static Future<void> recordExport(String id, double seconds) async =>
      (await minutes()).record(id, seconds);
}
