// اختيار لغة الواجهة (يوم 12، طلب أنس): زر "Language" متحرك وتفاعلي بشاشة
// الترحيب (زجاجي بحد ذهبي، لمعة تمرّ عليه وتوهّج نابض خفيف، وينضغط بلطف)،
// ولوحة سفلية فيها اللغات الأربع بأسمائها بلغاتها، تظهر بحركة متتابعة.
// أول ما يختار المستخدم لغة يتحول التطبيق كله فورًا (النصوص والاتجاه).
// (2026-12-01): إطار التحديد الذهبي ينزلق من اللغة الحالية إلى المختارة، ثم تُغلق
// اللوحة وتتبدّل الواجهة بانتقال ناعم ([ThemeReveal.crossFade]).
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/strings.dart';
import 'app_settings.dart';
import 'app_theme.dart';
import 'theme_reveal.dart';

/// الخط المناسب لاسم اللغة (العربية بخط الواجهة العربي، والباقي لاتيني).
TextStyle _langStyle(AppLang l, {double size = 17, FontWeight w = FontWeight.w600, Color? color}) =>
    TextStyle(fontFamily: kUiFont, fontSize: size, fontWeight: w, color: color, height: 1.3);

/// يفتح لوحة اختيار اللغة. يرجع اللغة المختارة (أو null لو أُغلقت).
Future<AppLang?> showLanguageSheet(BuildContext context) async {
  HapticFeedback.selectionClick();
  final picked = await showModalBottomSheet<AppLang>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) => const _LanguageSheet(),
  );
  if (picked != null && picked != AppSettings.effectiveLang) {
    HapticFeedback.mediumImpact();
    // ننتظر إغلاق اللوحة كي لا تظهر نصف مغلقة في صورة الانتقال.
    await Future<void>.delayed(const Duration(milliseconds: 230));
    void apply() => AppSettings.setLang(picked);
    if (context.mounted) {
      await ThemeReveal.crossFade(context, apply, toRtl: picked.direction == TextDirection.rtl);
    } else {
      apply();
    }
  } else if (picked != null && AppSettings.lang.value == null) {
    // تثبيت اختيار لغة الجهاز صراحةً.
    await AppSettings.setLang(picked);
  }
  return picked;
}

class _LanguageSheet extends StatefulWidget {
  const _LanguageSheet();

  @override
  State<_LanguageSheet> createState() => _LanguageSheetState();
}

class _LanguageSheetState extends State<_LanguageSheet> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 520))..forward();

  /// اللغة التي ضغطها المستخدم (الإطار الذهبي ينزلق إليها قبل الإغلاق).
  AppLang? _picked;

  static const double _tileH = 66, _gap = 8;

  Future<void> _pick(AppLang l) async {
    if (_picked != null) return;
    HapticFeedback.selectionClick();
    setState(() => _picked = l);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (mounted) Navigator.of(context).pop(l);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final current = AppSettings.effectiveLang;
    return SafeArea(
      top: false,
      child: Container(
        key: const ValueKey('language-sheet'),
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          color: p.dark ? const Color(0xF20A2C21) : const Color(0xF7FFFBF0),
          border: Border.all(color: AyahColors.gold.withValues(alpha: 0.6)),
          boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 30, offset: Offset(0, 10))],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: p.textMuted.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            Row(
              children: [
                const Icon(Icons.language_rounded, color: AyahColors.gold, size: 24),
                const SizedBox(width: 10),
                Text(context.tr('lang.title'),
                    style: TextStyle(
                        fontFamily: kUiFont, fontSize: 20, fontWeight: FontWeight.w700, color: p.text)),
              ],
            ),
            const SizedBox(height: 4),
            Text(context.tr('lang.hint'),
                style: TextStyle(fontFamily: kUiFont, fontSize: 12.5, height: 1.4, color: p.textMuted)),
            const SizedBox(height: 14),
            // إطار تحديد واحد ينزلق خلف الخيارات (بدل أن يختفي من خيار ويظهر في آخر).
            Stack(
              children: [
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeInOutCubic,
                  top: _gap + AppLang.values.indexOf(_picked ?? current) * (_tileH + _gap),
                  left: 0,
                  right: 0,
                  height: _tileH,
                  child: FadeTransition(
                    opacity: CurvedAnimation(parent: _c, curve: const Interval(0.2, 0.8)),
                    child: IgnorePointer(
                      child: DecoratedBox(
                        key: const ValueKey('language-highlight'),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          color: AyahColors.gold.withValues(alpha: 0.16),
                          border: Border.all(color: AyahColors.gold, width: 1.6),
                          boxShadow: [BoxShadow(color: AyahColors.gold.withValues(alpha: 0.18), blurRadius: 14)],
                        ),
                      ),
                    ),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, l) in AppLang.values.indexed)
                      AnimatedBuilder(
                        animation: _c,
                        builder: (_, child) {
                          final t = Curves.easeOutBack.transform(
                              ((_c.value - i * 0.12) / (1 - 0.36)).clamp(0.0, 1.0));
                          return Opacity(
                            opacity: t.clamp(0.0, 1.0),
                            child: Transform.translate(offset: Offset(0, 18 * (1 - t)), child: child),
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.only(top: _gap),
                          child: SizedBox(
                            height: _tileH,
                            child: _LanguageTile(
                              lang: l,
                              selected: l == (_picked ?? current),
                              onTap: () => _pick(l),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LanguageTile extends StatelessWidget {
  final AppLang lang;
  final bool selected;
  final VoidCallback onTap;
  const _LanguageTile({required this.lang, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final r = BorderRadius.circular(20);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: ValueKey('language-${lang.code}'),
        borderRadius: r,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          // التعبئة والحد الذهبي للمختار يرسمهما الإطار المنزلق خلف القائمة.
          decoration: BoxDecoration(
            borderRadius: r,
            border: Border.all(
                color: selected ? Colors.transparent : p.cardBorder.withValues(alpha: 0.6), width: 1),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AyahColors.gold.withValues(alpha: selected ? 0.3 : 0.12),
                ),
                child: Text(lang == AppLang.ar ? 'ع' : lang.code.toUpperCase(), // l10n-ignore
                    style: _langStyle(lang, size: 14, w: FontWeight.w700, color: p.accentText)),
              ),
              const SizedBox(width: 14),
              Expanded(
                // اسم اللغة بلغتها واتجاهها هي (العربية RTL حتى لو الواجهة LTR).
                child: Directionality(
                  textDirection: lang.direction,
                  child: Text(lang.nativeName,
                      textAlign: Directionality.of(context) == lang.direction
                          ? TextAlign.start
                          : TextAlign.end,
                      style: _langStyle(lang, color: p.text)),
                ),
              ),
              AnimatedScale(
                duration: const Duration(milliseconds: 260),
                curve: selected ? Curves.easeOutBack : Curves.easeIn,
                scale: selected ? 1 : 0,
                child: const Icon(Icons.check_circle_rounded, color: AyahColors.gold, size: 24),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// زر "Language" بشاشة الترحيب: زجاجي بحد ذهبي، كرة أرضية تتمايل بهدوء، لمعة
/// تمرّ عليه كل بضع ثوانٍ، وتوهّج نابض خفيف. يُضغط بلطف (تصغير بسيط) ويفتح
/// [showLanguageSheet].
class LanguageButton extends StatefulWidget {
  /// لإيقاف الحركة الدائمة (اللقطات والاختبارات).
  final bool animate;
  const LanguageButton({super.key, this.animate = true});

  @override
  State<LanguageButton> createState() => _LanguageButtonState();
}

class _LanguageButtonState extends State<LanguageButton> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 3600));
  bool _down = false;

  @override
  void initState() {
    super.initState();
    if (widget.animate) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return Semantics(
      button: true,
      label: 'Language',
      child: GestureDetector(
        key: const ValueKey('language-button'),
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: () => showLanguageSheet(context),
        child: AnimatedScale(
          duration: const Duration(milliseconds: 140),
          scale: _down ? 0.93 : 1,
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final v = _c.value;
              // توهّج نابض (موجة جيبية ناعمة).
              final glow = 0.18 + 0.14 * (0.5 + 0.5 * math.sin(v * 2 * math.pi));
              // اللمعة تمرّ في أول 35٪ من الدورة فقط.
              final sweep = (v / 0.35).clamp(0.0, 1.0);
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(40),
                  color: p.dark ? const Color(0x2EFFFFFF) : const Color(0xCCFFFFFF),
                  border: Border.all(color: AyahColors.gold.withValues(alpha: 0.85), width: 1.3),
                  boxShadow: [
                    BoxShadow(color: AyahColors.gold.withValues(alpha: glow), blurRadius: 18, spreadRadius: 1),
                  ],
                ),
                foregroundDecoration: sweep > 0 && sweep < 1
                    ? BoxDecoration(
                        borderRadius: BorderRadius.circular(40),
                        gradient: LinearGradient(
                          begin: Alignment(-1.6 + 3.2 * sweep, -0.4),
                          end: Alignment(-1.0 + 3.2 * sweep, 0.4),
                          colors: const [Color(0x00FFFFFF), Color(0x55FFF3C9), Color(0x00FFFFFF)],
                        ),
                      )
                    : null,
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Transform.rotate(
                        angle: 0.22 * math.sin(v * 2 * math.pi),
                        child: const Icon(Icons.language_rounded, color: AyahColors.gold, size: 20),
                      ),
                      const SizedBox(width: 8),
                      Text('Language',
                          style: TextStyle(
                              fontFamily: kUiFont,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.3,
                              color: p.text)),
                      const SizedBox(width: 6),
                      Text('· ${AppSettings.effectiveLang.nativeName}',
                          style: TextStyle(fontFamily: kUiFont, fontSize: 12.5, color: p.textMuted)),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
