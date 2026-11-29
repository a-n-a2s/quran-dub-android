// نصوص الواجهة بالأربع لغات (يوم 12): كل مفتاح بأربعة أعمدة غير فارغة، والوسطاء
// نفسها بكل الأعمدة، ولا نص عربي ثابت بشاشات الواجهة خارج جدول النصوص.
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_dub/l10n/strings.dart';
import 'package:quran_dub/l10n/strings_table.dart';

final _arabic = RegExp(r'[؀-ۿ]');
final _latinLetters = RegExp(r'[A-Za-z]');

Set<String> _params(String s) => {for (final m in RegExp(r'\{(\w+)\}').allMatches(s)) m.group(1)!};

void main() {
  test('كل مفتاح: أربعة أعمدة غير فارغة، والوسطاء متطابقة', () {
    expect(kStrings.length, greaterThan(300));
    kStrings.forEach((k, v) {
      expect(v.length, 4, reason: k);
      for (final s in v) {
        expect(s.trim(), isNotEmpty, reason: k);
      }
      final p = _params(v[0]);
      for (var i = 1; i < 4; i++) {
        expect(_params(v[i]), p, reason: '$k عمود $i');
      }
    });
  });

  test('العمود العربي عربي، والأعمدة الثلاثة بلا حروف عربية', () {
    kStrings.forEach((k, v) {
      // "Language" وأسماء المصادر اللاتينية مسموحة بالعربي؛ لكن لا بد من حرف عربي غالبًا.
      if (!_arabic.hasMatch(v[0])) {
        expect(_latinLetters.hasMatch(v[0]) || RegExp(r'^[\d{}٪%✅ •]+$').hasMatch(v[0]), isTrue, reason: k);
      }
      for (var i = 1; i < 4; i++) {
        expect(_arabic.hasMatch(v[i]), isFalse, reason: '$k عمود $i: ${v[i]}');
      }
    });
  });

  test('أخطاء عامية شائعة ممنوعة بالعمود العربي (القاعدة 4)', () {
    final bad = RegExp(r'(^|\s)(هلأ|هون|بدك|شو|لسا|اكبس|إنت|ما في|منشان|كتير)(\s|$|[،.؟])');
    kStrings.forEach((k, v) {
      expect(bad.hasMatch(v[0]), isFalse, reason: '$k: ${v[0]}');
    });
  });

  test('التبديل بين اللغات والأرقام والوسطاء', () {
    const ar = AppStrings(AppLang.ar), en = AppStrings(AppLang.en);
    const ms = AppStrings(AppLang.ms), id = AppStrings(AppLang.id);
    expect(ar.t('nav.home'), 'الرئيسية');
    expect(en.t('nav.home'), 'Home');
    expect(ms.t('nav.home'), 'Utama');
    expect(id.t('nav.home'), 'Beranda');
    expect(ar.t('analysis.found', {'n': 12}), 'وجدنا ١٢ آية');
    expect(en.t('analysis.found', {'n': 12}), 'We found 12 verses');
    expect(en.t('home.hello', {'name': 'Anas'}), 'Welcome, Anas');
    expect(AppLang.values.map((l) => l.nativeName),
        ['العربية', 'English', 'Bahasa Melayu', 'Bahasa Indonesia']);
    expect(AppLang.ar.isRtl, isTrue);
    expect(AppLang.en.isRtl || AppLang.ms.isRtl || AppLang.id.isRtl, isFalse);
    expect(AppLang.fromCode('in'), AppLang.id);
    expect(AppLang.fromCode('ms-MY'), AppLang.ms);
    expect(AppLang.fromDevice(const [Locale('fr'), Locale('id', 'ID')]), AppLang.id);
    expect(AppLang.fromDevice(const [Locale('fr')]), AppLang.ar);
  });

  test('كل مفتاح مستعمل بالكود موجود بالجدول', () {
    final used = <String>{};
    final re = RegExp(r'''(?:\btr|trNow|\.t)\(\s*'([a-zA-Z][\w.]*)'(?:\s*[,)])''');
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      for (final line in f.readAsLinesSync()) {
        if (line.trimLeft().startsWith('//')) continue;
        for (final m in re.allMatches(line)) {
          used.add(m.group(1)!);
        }
      }
    }
    final missing = used.where((k) => !kStrings.containsKey(k)).toList()..sort();
    expect(missing, isEmpty);
  });

  test('لا نص عربي ثابت في شاشات الواجهة (كله من جدول النصوص)', () {
    // الملفات المسموح فيها نص عربي: محتوى قرآني/مصحفي، وأدوات المطوّر.
    const allowed = {
      'lib/debug/asr_debug_panel.dart', // أدوات المطوّر (مخفية) — يوم 14
      'lib/screens/mushaf/mushaf_page_view.dart', // صفحة المصحف نفسها (عربية بطبيعتها)
    };
    final dirs = ['lib/screens', 'lib/ui'];
    final offenders = <String>[];
    final literal = RegExp(r"""'[^'\n]*[؀-ۿ][^'\n]*'""");
    for (final d in dirs) {
      for (final f in Directory(d).listSync(recursive: true).whereType<File>()) {
        final path = f.path.replaceAll('\\', '/');
        if (!path.endsWith('.dart') || allowed.contains(path)) continue;
        final lines = f.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i].trimLeft();
          if (line.startsWith('//')) continue;
          // تقارير تشخيصية تُنسخ لأنس (ليست واجهة)، أو حرف "ع" رمزًا للعربية.
          if (line.endsWith('// l10n-ignore')) continue;
          final code = line.split(' // ').first;
          if (literal.hasMatch(code)) offenders.add('$path:${i + 1}: $line');
        }
      }
    }
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });
}
