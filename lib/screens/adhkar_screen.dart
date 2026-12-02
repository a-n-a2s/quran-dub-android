// أذكار الصباح والمساء (طلب أنس 2026-12-01): بطاقة بالرئيسية، تفتح نافذة
// منبثقة بخيارين (الصباح / المساء)، وكل خيار يفتح قائمة الأذكار بعدّاد لكل
// ذكر وترجمته بلغة الواجهة. كل النصوص من جدول اللغات.
import '../usage/usage_tracker.dart';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../adhkar/adhkar_data.dart';
import '../l10n/strings.dart';
import '../overlay/ayah_font.dart';
import '../ui/app_theme.dart';
import '../ui/ayah_widgets.dart';

/// بطاقة "أذكار الصباح والمساء" بالرئيسية.
class AdhkarFeatureCard extends StatelessWidget {
  const AdhkarFeatureCard({super.key});

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return GlassCard(
      key: const ValueKey('home-adhkar-card'),
      padding: const EdgeInsets.fromLTRB(18, 18, 16, 18),
      onTap: () => showAdhkarChooser(context),
      child: Row(
        children: [
          const _SunMoonEmblem(size: 72),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr('adhkar.title'),
                    style: TextStyle(
                        fontFamily: kUiFont,
                        fontSize: 21,
                        height: 1.3,
                        fontWeight: FontWeight.w700,
                        color: p.text)),
                const SizedBox(height: 6),
                Text(context.tr('adhkar.desc'),
                    style: TextStyle(
                        fontFamily: kUiFont, fontSize: 13, height: 1.45, color: p.textMuted)),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Icon(Icons.chevron_right_rounded, color: p.accentText, size: 28),
        ],
      ),
    );
  }
}

/// شعار: شمس وقمر متقابلان داخل حلقة ذهبية.
class _SunMoonEmblem extends StatelessWidget {
  final double size;
  const _SunMoonEmblem({required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AyahColors.deep,
        border: Border.all(color: AyahColors.gold, width: 2),
        boxShadow: [BoxShadow(color: AyahColors.gold.withValues(alpha: 0.28), blurRadius: 14)],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            left: size * 0.14,
            top: size * 0.16,
            child: Icon(Icons.wb_sunny_rounded, size: size * 0.38, color: AyahColors.gold),
          ),
          Positioned(
            right: size * 0.14,
            bottom: size * 0.16,
            child: Icon(Icons.nightlight_round, size: size * 0.36, color: AyahColors.ivory),
          ),
        ],
      ),
    );
  }
}

/// النافذة المنبثقة بخيارين: تنبثق من الوسط بتكبير وتلاشٍ، ويظهر الخياران
/// تباعًا.
Future<void> showAdhkarChooser(BuildContext context) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: context.tr('adhkar.close'),
    barrierColor: const Color(0x99000000),
    transitionDuration: const Duration(milliseconds: 380),
    pageBuilder: (ctx, _, __) => const _AdhkarChooser(),
    transitionBuilder: (ctx, anim, _, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutBack, reverseCurve: Curves.easeIn);
      return FadeTransition(
        opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
        child: ScaleTransition(scale: Tween<double>(begin: 0.82, end: 1).animate(curved), child: child),
      );
    },
  );
}

class _AdhkarChooser extends StatefulWidget {
  const _AdhkarChooser();

  @override
  State<_AdhkarChooser> createState() => _AdhkarChooserState();
}

class _AdhkarChooserState extends State<_AdhkarChooser> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Animation<double> _step(double from, double to) =>
      CurvedAnimation(parent: _c, curve: Interval(from, to, curve: Curves.easeOutCubic));

  void _open(AdhkarKind kind) {
    final nav = Navigator.of(context);
    nav.pop();
    nav.push(MaterialPageRoute<void>(builder: (_) => AdhkarScreen(kind: kind)));
  }

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final a1 = _step(0.25, 0.7), a2 = _step(0.4, 0.9);
    Widget tile(Animation<double> a, AdhkarKind kind) => FadeTransition(
          opacity: a,
          child: SlideTransition(
            position: Tween<Offset>(begin: const Offset(0, 0.25), end: Offset.zero).animate(a),
            child: _KindTile(kind: kind, onTap: () => _open(kind)),
          ),
        );
    return Center(
      child: Material(
        color: Colors.transparent,
        child: Container(
          key: const ValueKey('adhkar-chooser'),
          margin: const EdgeInsets.symmetric(horizontal: 24),
          constraints: const BoxConstraints(maxWidth: 420),
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [p.bgTop, p.bgBottom],
            ),
            border: Border.all(color: AyahColors.gold, width: 1.4),
            boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 30, offset: Offset(0, 14))],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(context.tr('adhkar.title'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontFamily: kUiFont, fontSize: 21, fontWeight: FontWeight.w700, color: p.text)),
              const SizedBox(height: 4),
              Text(context.tr('adhkar.choose'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: kUiFont, fontSize: 13, color: p.textMuted)),
              const SizedBox(height: 18),
              tile(a1, AdhkarKind.morning),
              const SizedBox(height: 12),
              tile(a2, AdhkarKind.evening),
            ],
          ),
        ),
      ),
    );
  }
}

class _KindTile extends StatelessWidget {
  final AdhkarKind kind;
  final VoidCallback onTap;
  const _KindTile({required this.kind, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final morning = kind == AdhkarKind.morning;
    return GlassCard(
      key: ValueKey(morning ? 'adhkar-morning' : 'adhkar-evening'),
      highlight: true,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AyahColors.deep,
              border: Border.all(color: AyahColors.gold, width: 1.6),
            ),
            child: Icon(morning ? Icons.wb_sunny_rounded : Icons.nightlight_round,
                color: morning ? AyahColors.gold : AyahColors.ivory, size: 28),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr(morning ? 'adhkar.morning' : 'adhkar.evening'),
                    style: TextStyle(
                        fontFamily: kUiFont,
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: p.text)),
                const SizedBox(height: 2),
                Text(context.tr(morning ? 'adhkar.morningSub' : 'adhkar.eveningSub'),
                    style: TextStyle(fontFamily: kUiFont, fontSize: 12.5, color: p.textMuted)),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: p.accentText, size: 26),
        ],
      ),
    );
  }
}

/// قائمة أذكار الصباح أو المساء بعدّاد لكل ذكر.
class AdhkarScreen extends StatefulWidget {
  final AdhkarKind kind;
  final List<Dhikr>? itemsForTest;
  const AdhkarScreen({super.key, required this.kind, this.itemsForTest});

  @override
  State<AdhkarScreen> createState() => _AdhkarScreenState();
}

class _AdhkarScreenState extends State<AdhkarScreen> with WidgetsBindingObserver, UsageTracking<AdhkarScreen> {
  @override
  String get usageFeature => 'adhkar';

  late final Future<List<Dhikr>> _items =
      widget.itemsForTest != null ? Future.value(widget.itemsForTest) : AdhkarRepository.instance.load();
  final Map<int, int> _counts = {};
  final ScrollController _scroll = ScrollController();
  final ValueNotifier<bool> _pinned = ValueNotifier(false);
  int _taps = 0; // يزداد مع كل ضغطة ليُحرّك نبضة العدّاد الثابت

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      final far = _scroll.hasClients && _scroll.offset > 120;
      if (far != _pinned.value) _pinned.value = far;
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _pinned.dispose();
    super.dispose();
  }

  void _tap(Dhikr d) {
    final c = _counts[d.id] ?? 0;
    if (c >= d.repeat) return;
    setState(() {
      _counts[d.id] = c + 1;
      _taps++;
    });
    if (c + 1 == d.repeat) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.selectionClick();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final morning = widget.kind == AdhkarKind.morning;
    final lang = AppStrings.of(context).lang;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(context.tr(morning ? 'adhkar.morning' : 'adhkar.evening')),
        actions: [
          IconButton(
            key: const ValueKey('adhkar-reset'),
            tooltip: context.tr('adhkar.reset'),
            onPressed: () => setState(() {
              _counts.clear();
              _taps++;
            }),
            icon: const Icon(Icons.restart_alt_rounded),
          ),
        ],
      ),
      body: AyahBackground(
        child: SafeArea(
          child: FutureBuilder<List<Dhikr>>(
            future: _items,
            builder: (context, snap) {
              if (!snap.hasData) {
                return const Center(child: GoldLoader());
              }
              final items = snap.data!;
              final done = [for (final d in items) if ((_counts[d.id] ?? 0) >= d.repeat) d].length;
              final hasTr = lang != AppLang.ar && items.any((d) => d.translation(lang.code) != null);
              final s = AppStrings.of(context);
              return Stack(children: [
                ListView(
                controller: _scroll,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  GlassCard(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                            context.tr('adhkar.progress',
                                {'done': done, 'total': items.length}),
                            style: TextStyle(
                                fontFamily: kUiFont,
                                fontWeight: FontWeight.w600,
                                color: p.text)),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: items.isEmpty ? 0 : done / items.length,
                            minHeight: 6,
                            color: AyahColors.gold,
                            backgroundColor: p.cardBorder.withValues(alpha: 0.3),
                          ),
                        ),
                        if (!morning) ...[
                          const SizedBox(height: 8),
                          Text(context.tr('adhkar.eveningNote'),
                              style: TextStyle(
                                  fontFamily: kUiFont, fontSize: 12.5, height: 1.4, color: p.textMuted)),
                        ],
                        if (lang != AppLang.ar && !hasTr) ...[
                          const SizedBox(height: 8),
                          Text(context.tr('adhkar.noTranslation'),
                              key: const ValueKey('adhkar-no-translation'),
                              style: TextStyle(
                                  fontFamily: kUiFont, fontSize: 12.5, height: 1.4, color: p.textMuted)),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (final d in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _DhikrCard(
                        dhikr: d,
                        count: _counts[d.id] ?? 0,
                        translation: lang == AppLang.ar ? null : d.translation(lang.code),
                        digits: s.digits,
                        onTap: () => _tap(d),
                      ),
                    ),
                ],
                ),
                Positioned(
                  top: 6,
                  left: 16,
                  right: 16,
                  child: ValueListenableBuilder<bool>(
                    valueListenable: _pinned,
                    builder: (context, pinned, _) => IgnorePointer(
                      ignoring: !pinned,
                      child: AnimatedSlide(
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutBack,
                        offset: pinned ? Offset.zero : const Offset(0, -1.6),
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 200),
                          opacity: pinned ? 1 : 0,
                          child: _PinnedCounter(
                            done: done,
                            total: items.length,
                            taps: _taps,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ]);
            },
          ),
        ),
      ),
    );
  }
}

/// عدّاد ثابت شفاف بلون مختلف يظهر عند النزول، ويَنبض مع كل ضغطة.
class _PinnedCounter extends StatelessWidget {
  final int done;
  final int total;
  final int taps;
  const _PinnedCounter({required this.done, required this.total, required this.taps});

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    const tint = Color(0xFF2BB5A0); // فيروزي شفاف يتميّز عن ذهبي البطاقة
    final r = BorderRadius.circular(22);
    return TweenAnimationBuilder<double>(
      key: ValueKey(taps),
      tween: Tween(begin: 1, end: 0),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Transform.scale(
        scale: 1 + 0.06 * t,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: r,
            boxShadow: [
              BoxShadow(
                  color: tint.withValues(alpha: 0.18 + 0.4 * t),
                  blurRadius: 14 + 16 * t,
                  spreadRadius: 2 * t),
            ],
          ),
          child: child,
        ),
      ),
      child: ClipRRect(
        borderRadius: r,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: r,
              color: tint.withValues(alpha: p.dark ? 0.22 : 0.20),
              border: Border.all(color: tint.withValues(alpha: 0.55)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr('adhkar.progress', {'done': done, 'total': total}),
                    style: TextStyle(
                        fontFamily: kUiFont, fontWeight: FontWeight.w700, color: p.text)),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: total == 0 ? 0 : done / total),
                    duration: const Duration(milliseconds: 350),
                    curve: Curves.easeOutCubic,
                    builder: (context, v, _) => LinearProgressIndicator(
                      value: v,
                      minHeight: 6,
                      color: tint,
                      backgroundColor: p.cardBorder.withValues(alpha: 0.3),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DhikrCard extends StatelessWidget {
  final Dhikr dhikr;
  final int count;
  final String? translation;
  final String Function(String) digits;
  final VoidCallback onTap;
  const _DhikrCard({
    required this.dhikr,
    required this.count,
    required this.translation,
    required this.digits,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final finished = count >= dhikr.repeat;
    return GlassCard(
      key: ValueKey('dhikr-${dhikr.id}'),
      highlight: finished,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Directionality(
            textDirection: TextDirection.rtl,
            child: Text(dhikr.ar,
                textAlign: TextAlign.start,
                style: TextStyle(
                    fontFamily: AyahFont.amiriQuran.family,
                    fontSize: 22,
                    height: 1.9,
                    color: p.text)),
          ),
          if (translation != null) ...[
            const SizedBox(height: 10),
            Divider(height: 1, color: p.cardBorder.withValues(alpha: 0.5)),
            const SizedBox(height: 10),
            Text(translation!,
                style: TextStyle(fontFamily: kUiFont, fontSize: 14, height: 1.55, color: p.textMuted)),
          ],
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: finished ? AyahColors.gold : p.card,
                border: Border.all(color: p.cardBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (finished) ...[
                    const Icon(Icons.check_rounded, size: 18, color: AyahColors.deep),
                    const SizedBox(width: 6),
                  ],
                  Text(digits('$count / ${dhikr.repeat}'),
                      key: ValueKey('dhikr-count-${dhikr.id}'),
                      style: TextStyle(
                          fontFamily: kUiFont,
                          fontWeight: FontWeight.w700,
                          color: finished ? AyahColors.deep : p.accentText)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
