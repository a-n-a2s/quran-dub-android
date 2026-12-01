import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'data/quran_database.dart';
import 'l10n/strings.dart';
import 'profile/user_profile.dart';
import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'ui/app_settings.dart';
import 'ui/app_theme.dart';
import 'ui/theme_reveal.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppSettings.load();
  // تجهيز قاعدة بيانات القرآن بالخلفية من أول فتح (بدل شاشة فحص).
  QuranDatabase.instance.database.ignore();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: AyahColors.deep,
  ));
  runApp(const QuranDubApp());
}

/// تطبيق "آية ستوديو – Ayah Studio" (اسم مبدئي)
/// يطابق أي فيديو فيه تلاوة قرآنية مع نص القرآن والتفسير الميسر تلقائياً.
class QuranDubApp extends StatelessWidget {
  const QuranDubApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppLang?>(
      valueListenable: AppSettings.lang,
      builder: (context, _, __) {
        final lang = AppSettings.effectiveLang;
        AppStrings.current = AppStrings(lang);
        return ValueListenableBuilder<bool>(
          valueListenable: AppSettings.dark,
          builder: (context, dark, _) => MaterialApp(
            onGenerateTitle: (c) => c.tr('app.name'),
            debugShowCheckedModeBanner: false,
            theme: buildAyahTheme(dark: dark),
            // التبديل يمرّ بـ ThemeReveal (دائرة تكشف الثيم الجديد)، فلا نمزج الثيم
            // كله بكل إطار (كان هو سبب التقطّع).
            themeAnimationDuration: Duration.zero,
            // لغات الواجهة الأربع (يوم 12): الاتجاه يأتي من اللغة (العربية RTL،
            // والباقي LTR). النص القرآني والتفسير العربي يفرضان RTL بأنفسهما.
            locale: lang.locale,
            supportedLocales: [for (final l in AppLang.values) l.locale],
            localizationsDelegates: const [
              AppStringsDelegate(),
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            // تغيير الثيم واللغة كلاهما يمرّ بـ ThemeReveal (صورة للشاشة تغطي إطار
            // البناء الثقيل، ثم حركة على كرت الشاشة فقط).
            builder: (context, child) => ThemeReveal(child: child!),
            // أول فتح بس: الترحيب والتسجيل (يوم 11). بعد الحفظ بتتبدّل للرئيسية.
            home: ValueListenableBuilder<UserProfile?>(
              valueListenable: AppSettings.profile,
              builder: (context, profile, _) => AnimatedSwitcher(
                duration: const Duration(milliseconds: 600),
                switchInCurve: Curves.easeOutCubic,
                child: profile == null
                    ? const OnboardingScreen(key: ValueKey('onboarding'))
                    : const HomeShell(key: ValueKey('home')),
              ),
            ),
          ),
        );
      },
    );
  }
}
