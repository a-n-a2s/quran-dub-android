// نصوص الواجهة بالأربع لغات (يوم 12). كل نص بمفتاح واحد بجدول `kStrings`
// (strings_table.dart) بأربعة أعمدة: العربية الفصحى (المصدر، القاعدة 4)،
// English، Bahasa Melayu، Bahasa Indonesia.
//
// الاستعمال داخل الواجهة: `context.tr('key')` أو `context.tr('key', {'n': 3})`
// (الوسيط يُكتب بالنص هكذا: `{n}`). تغيير اللغة يعيد بناء كل من استعمل
// `context.tr` تلقائيًا (عبر `Localizations`)، بلا إعادة تشغيل.
// خارج الواجهة (رسائل خطأ بلا BuildContext): `trNow('key')`.
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'app_lang.dart';
import 'strings_table.dart';

export 'app_lang.dart';

class AppStrings {
  final AppLang lang;
  const AppStrings(this.lang);

  /// لغة الواجهة الحالية (لما لا يوجد BuildContext).
  static AppStrings current = const AppStrings(AppLang.ar);

  static AppStrings of(BuildContext context) =>
      Localizations.of<AppStrings>(context, AppStrings) ?? current;

  /// النص المترجم. المفتاح غير الموجود يرجع المفتاح نفسه (والاختبار
  /// `test/l10n/strings_table_test.dart` يمنع ذلك).
  String t(String key, [Map<String, Object?>? args]) {
    final row = kStrings[key];
    var s = row == null ? key : row[lang.column];
    if (args != null) {
      args.forEach((k, v) {
        final val = v is num ? digits('$v') : '$v';
        s = s.replaceAll('{$k}', val);
      });
    }
    return s;
  }

  /// أرقام الواجهة: عربية-هندية بالعربية، ولاتينية بباقي اللغات.
  String digits(String s) => lang == AppLang.ar ? arabicIndicDigits(s) : s;

  TextDirection get direction => lang.direction;
}

/// أرقام عربية-هندية دائمًا (للعربية).
String arabicIndicDigits(String s) {
  const d = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  final b = StringBuffer();
  for (final c in s.codeUnits) {
    if (c >= 48 && c <= 57) {
      b.write(d[c - 48]);
    } else {
      b.writeCharCode(c);
    }
  }
  return b.toString();
}

extension AppStringsContext on BuildContext {
  String tr(String key, [Map<String, Object?>? args]) => AppStrings.of(this).t(key, args);
  AppStrings get strings => AppStrings.of(this);
  AppLang get appLang => AppStrings.of(this).lang;
}

/// بلا BuildContext (رسائل الأخطاء والاستثناءات).
String trNow(String key, [Map<String, Object?>? args]) => AppStrings.current.t(key, args);

class AppStringsDelegate extends LocalizationsDelegate<AppStrings> {
  const AppStringsDelegate();

  @override
  bool isSupported(Locale locale) => AppLang.fromCode(locale.languageCode) != null;

  @override
  Future<AppStrings> load(Locale locale) {
    final s = AppStrings(AppLang.fromCode(locale.languageCode) ?? AppLang.ar);
    AppStrings.current = s;
    return SynchronousFuture(s);
  }

  @override
  bool shouldReload(AppStringsDelegate old) => false;
}
