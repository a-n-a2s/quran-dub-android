// أسماء الله الحسنى (طلب أنس 2026-12-02): بطاقة بالرئيسية (اسم اليوم)، وصفحة شبكة
// الأسماء مع بحث، وصفحة اسم بتقليب أفقي ومعنى بلغة الواجهة، ونسخ ومشاركة.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/strings.dart';
import '../names/names_data.dart';
import '../overlay/ayah_font.dart';
import '../platform/text_share.dart';
import '../ui/app_theme.dart';
import '../ui/ayah_widgets.dart';
import '../ui/name_medallion.dart';
import '../usage/usage_tracker.dart';

String namesShareText(NameEntry e, AppLang lang) => lang == AppLang.ar
    ? '${e.ar}\n${e.meaningAr}'
    : '${e.ar} (${e.tr})\n${e.meaning(lang.code)}';

// ───────────────────────── بطاقة الرئيسية ─────────────────────────

class NamesFeatureCard extends StatefulWidget {
  final NamesData? dataForTest;
  const NamesFeatureCard({super.key, this.dataForTest});

  @override
  State<NamesFeatureCard> createState() => _NamesFeatureCardState();
}

class _NamesFeatureCardState extends State<NamesFeatureCard> {
  late final Future<NamesData> _data =
      widget.dataForTest != null ? Future.value(widget.dataForTest) : NamesRepository.instance.load();

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return FutureBuilder<NamesData>(
      future: _data,
      builder: (context, snap) {
        final data = snap.data;
        final today = data?.ofDay(DateTime.now());
        // يوم 14: مربّع جنب "دليل الصلاة والحج والعمرة" بدل شريط طويل.
        return FeatureTile(
          key: const Key('home-names-card'),
          onTap: () {
            HapticFeedback.selectionClick();
            Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => NamesScreen(dataForTest: widget.dataForTest)));
          },
          emblem: Padding(
            padding: const EdgeInsets.all(8),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 400),
              child: today == null
                  ? Icon(Icons.auto_awesome_rounded, color: p.accentText, size: 30)
                  : NameGradient(
                      colors: nameHue(today.n, p.dark),
                      child: FitText(nameDisplay(today),
                          key: Key('home-names-today-${today.n}'),
                          alignment: Alignment.center,
                          style: TextStyle(fontFamily: AyahFont.kfgqpcHafs.family, fontSize: 30, height: 1.6, color: Colors.white)),
                    ),
            ),
          ),
          title: context.tr('names.title'),
          subtitle: today == null
              ? context.tr('names.cardSub')
              : '${context.tr('names.ofDay')}: ${context.appLang == AppLang.ar ? today.ar : today.tr}',
        );
      },
    );
  }
}

// ───────────────────────── شبكة الأسماء ─────────────────────────

class NamesScreen extends StatefulWidget {
  final NamesData? dataForTest;
  const NamesScreen({super.key, this.dataForTest});

  @override
  State<NamesScreen> createState() => _NamesScreenState();
}

class _NamesScreenState extends State<NamesScreen> with WidgetsBindingObserver, UsageTracking<NamesScreen> {
  @override
  String get usageFeature => 'names';

  late final Future<NamesData> _data =
      widget.dataForTest != null ? Future.value(widget.dataForTest) : NamesRepository.instance.load();
  final _search = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _openDetail(NamesData data, NameEntry e) {
    HapticFeedback.selectionClick();
    FocusScope.of(context).unfocus();
    Navigator.of(context).push(PageRouteBuilder<void>(
      opaque: true,
      transitionDuration: const Duration(milliseconds: 320),
      pageBuilder: (_, __, ___) => NameDetailScreen(names: data.names, initial: e.n - 1),
      transitionsBuilder: (_, a, __, child) => FadeTransition(
        opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
        child: ScaleTransition(scale: Tween(begin: 0.96, end: 1.0).animate(a), child: child),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final lang = context.appLang;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: Text(context.tr('names.title'))),
      body: AyahBackground(
        child: SafeArea(
          child: FutureBuilder<NamesData>(
            future: _data,
            builder: (context, snap) {
              final data = snap.data;
              if (data == null) return const Center(child: GoldLoader());
              final list = data.search(_q, lang.code);
              final today = data.ofDay(DateTime.now());
              return CustomScrollView(
                physics: const BouncingScrollPhysics(),
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    sliver: SliverToBoxAdapter(
                      child: GlassCard(
                        key: const Key('names-hadith'),
                        child: Column(
                          children: [
                            Text(context.tr('names.hadith'),
                                textAlign: TextAlign.center,
                                style: TextStyle(fontFamily: kUiFont, fontSize: 15, height: 1.6, color: p.text)),
                            const SizedBox(height: 6),
                            Text(context.tr('names.hadithSource'),
                                style: TextStyle(fontFamily: kUiFont, fontSize: 12.5, color: p.accentText)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    sliver: SliverToBoxAdapter(
                      child: TextField(
                        key: const Key('names-search'),
                        controller: _search,
                        onChanged: (v) => setState(() => _q = v),
                        style: TextStyle(fontFamily: kUiFont, fontSize: 16, color: p.text),
                        decoration: InputDecoration(
                          hintText: context.tr('names.search'),
                          prefixIcon: Icon(Icons.search_rounded, color: p.accentText),
                        ),
                      ),
                    ),
                  ),
                  if (_q.trim().isEmpty)
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      sliver: SliverToBoxAdapter(
                        child: GlassCard(
                          key: const Key('names-today'),
                          highlight: true,
                          onTap: () => _openDetail(data, today),
                          child: Row(children: [
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(context.tr('names.ofDay'),
                                    style: TextStyle(fontFamily: kUiFont, fontSize: 13, color: p.accentText)),
                                const SizedBox(height: 2),
                                Text(lang == AppLang.ar ? today.meaningAr : today.meaning(lang.code),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontFamily: kUiFont, fontSize: 13.5, height: 1.4, color: p.textMuted)),
                              ]),
                            ),
                            const SizedBox(width: 12),
                            NameGradient(
                              colors: nameHue(today.n, p.dark),
                              child: Text(nameDisplay(today),
                                  style: TextStyle(
                                      fontFamily: AyahFont.kfgqpcHafs.family, fontSize: 34, height: 1.5, color: Colors.white)),
                            ),
                          ]),
                        ),
                      ),
                    ),
                  if (list.isEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text(context.tr('names.noResult'),
                            key: const Key('names-empty'),
                            textAlign: TextAlign.center,
                            style: TextStyle(fontFamily: kUiFont, color: p.textMuted)),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
                      sliver: SliverGrid.builder(
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          childAspectRatio: 0.95,
                        ),
                        itemCount: list.length,
                        itemBuilder: (_, i) => _NameTile(entry: list[i], onTap: () => _openDetail(data, list[i])),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// نص الاسم بخط مصحف المدينة مشكولًا (يوم 14، طلب أنس: أكبر وبالحركات).
String nameDisplay(NameEntry e) => AyahFont.kfgqpcHafs.prepare(e.voc);

class _NameTile extends StatelessWidget {
  final NameEntry entry;
  final VoidCallback onTap;
  const _NameTile({required this.entry, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final hue = nameHue(entry.n, p.dark);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 260 + (entry.n % 9) * 40),
      curve: Curves.easeOutCubic,
      builder: (_, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, 14 * (1 - t)), child: child),
      ),
      child: GlassCard(
        key: Key('names-tile-${entry.n}'),
        radius: 18,
        padding: EdgeInsets.zero,
        borderColor: hue[1].withValues(alpha: 0.45),
        onTap: onTap,
        child: Stack(
          children: [
            PositionedDirectional(
              top: 6,
              start: 8,
              child: Text(AppStrings.of(context).digits('${entry.n}'),
                  style: TextStyle(fontFamily: kUiFont, fontSize: 10.5, color: p.textMuted)),
            ),
            // الاسم بنص المربّع تمامًا (كان نازل لتحت بسبب الرقم فوقه).
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 14, 8, 18),
                child: Center(
                  child: Hero(
                    tag: 'name-${entry.n}',
                    child: NameGradient(
                      colors: hue,
                      child: FitText(nameDisplay(entry),
                          key: Key('names-tile-text-${entry.n}'),
                          alignment: Alignment.center,
                          style: TextStyle(
                              fontFamily: AyahFont.kfgqpcHafs.family, fontSize: 34, height: 1.6, color: Colors.white)),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 4,
              right: 4,
              bottom: 5,
              child: FitText(entry.tr,
                  alignment: Alignment.center,
                  style: TextStyle(fontFamily: kUiFont, fontSize: 10.5, color: p.textMuted)),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────── صفحة اسم ─────────────────────────

class NameDetailScreen extends StatefulWidget {
  final List<NameEntry> names;
  final int initial;
  const NameDetailScreen({super.key, required this.names, required this.initial});

  /// الحركة الهادئة المستمرة (دوران الزخرفة ولمعة الاسم). الاختبارات اللي
  /// بتستنى سكون الشاشة (pumpAndSettle) بتطفيها.
  @visibleForTesting
  static bool ambientMotion = true;

  @override
  State<NameDetailScreen> createState() => _NameDetailScreenState();
}

class _NameDetailScreenState extends State<NameDetailScreen>
    with WidgetsBindingObserver, UsageTracking<NameDetailScreen>, SingleTickerProviderStateMixin {
  @override
  String get usageFeature => 'names';

  static const double _medallion = 250;
  static const double _topGap = 18;

  late final PageController _pc = PageController(initialPage: widget.initial);
  late int _page = widget.initial;

  /// دوران بطيء (24 ثانية للدورة) يحرّك الزخرفة ولمعة الاسم.
  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(seconds: 24));

  @override
  void initState() {
    super.initState();
    if (NameDetailScreen.ambientMotion) _spin.repeat();
  }

  @override
  void dispose() {
    _spin.dispose();
    _pc.dispose();
    super.dispose();
  }

  void _go(int d) {
    final t = (_page + d).clamp(0, widget.names.length - 1);
    HapticFeedback.selectionClick();
    _pc.animateToPage(t, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
  }

  Future<void> _copy(NameEntry e) async {
    await Clipboard.setData(ClipboardData(text: namesShareText(e, context.appLang)));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(context.tr('names.copied'))));
  }

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final lang = context.appLang;
    final e = widget.names[_page];
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(context.tr('names.counter', {'n': e.n, 't': widget.names.length}), key: const Key('names-counter')),
        actions: [
          IconButton(
            key: const Key('names-copy'),
            tooltip: context.tr('names.copy'),
            onPressed: () => _copy(e),
            icon: const Icon(Icons.copy_rounded),
          ),
          IconButton(
            key: const Key('names-share'),
            tooltip: context.tr('names.share'),
            onPressed: () => TextShare.share(namesShareText(e, lang), title: context.tr('names.title')),
            icon: const Icon(Icons.ios_share_rounded),
          ),
        ],
      ),
      body: AyahBackground(
        child: SafeArea(
          child: Stack(
            children: [
              PageView.builder(
                key: const Key('names-pages'),
                controller: _pc,
                itemCount: widget.names.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (_, i) {
                  final n = widget.names[i];
                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, _topGap, 24, 40),
                    child: Column(
                      children: [
                        _NameMedallion(
                          key: ValueKey('names-medallion-${n.n}'),
                          entry: n,
                          size: _medallion,
                          spin: _spin,
                        ),
                        const SizedBox(height: 18),
                        Text(n.tr,
                            style: TextStyle(fontFamily: kUiFont, fontSize: 22, fontWeight: FontWeight.w700, color: p.text)),
                        const SizedBox(height: 14),
                        GlassCard(
                          child: Text(lang == AppLang.ar ? n.meaningAr : n.meaning(lang.code),
                              key: Key('names-meaning-${n.n}'),
                              textAlign: TextAlign.center,
                              style: TextStyle(fontFamily: kUiFont, fontSize: 17, height: 1.6, color: p.text)),
                        ),
                      ],
                    ),
                  );
                },
              ),
              // الأسهم بمستوى نص الزخرفة على الجانبين (يوم 14، طلب أنس: كانت نازلة لتحت).
              Positioned(
                key: const Key('names-arrows'),
                left: 6,
                right: 6,
                top: _topGap + _medallion / 2 - 24,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton.filledTonal(
                      key: const Key('names-prev'),
                      tooltip: context.tr('names.prev'),
                      onPressed: _page > 0 ? () => _go(-1) : null,
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                    IconButton.filledTonal(
                      key: const Key('names-next'),
                      tooltip: context.tr('names.next'),
                      onPressed: _page < widget.names.length - 1 ? () => _go(1) : null,
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// الاسم المفتوح بزخرفة متحركة (يوم 14، بدل الدائرة البسيطة): الزخرفة تنفتح
/// والاسم يكبر بلطف أول ما يظهر، وكل كبسة عليه تعيد الحركة مع نبضة.
class _NameMedallion extends StatefulWidget {
  final NameEntry entry;
  final double size;
  final Animation<double> spin;
  const _NameMedallion({super.key, required this.entry, required this.size, required this.spin});

  @override
  State<_NameMedallion> createState() => _NameMedallionState();
}

class _NameMedallionState extends State<_NameMedallion> with SingleTickerProviderStateMixin {
  late final AnimationController _open =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..forward();

  @override
  void dispose() {
    _open.dispose();
    super.dispose();
  }

  void _replay() {
    HapticFeedback.lightImpact();
    _open.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final hue = nameHue(widget.entry.n, p.dark);
    final n = widget.entry;
    return GestureDetector(
      key: Key('names-medallion-tap-${n.n}'),
      behavior: HitTestBehavior.opaque,
      onTap: _replay,
      child: SizedBox.square(
        dimension: widget.size,
        child: AnimatedBuilder(
          animation: Listenable.merge([_open, widget.spin]),
          builder: (_, __) {
            final o = _open.value;
            final pop = Curves.easeOutBack.transform(((o - 0.15) / 0.85).clamp(0.0, 1.0));
            // نبضة "تنفّس" خفيفة بعد الانفتاح.
            final breath = 1 + 0.025 * math.sin(widget.spin.value * 2 * math.pi * 3);
            return CustomPaint(
              painter: NameMedallionPainter(open: o, spin: widget.spin.value, colors: hue, dark: p.dark),
              child: Center(
                child: Opacity(
                  opacity: pop.clamp(0.0, 1.0),
                  child: Transform.scale(
                    scale: (0.7 + 0.3 * pop) * breath,
                    child: Padding(
                      padding: EdgeInsets.all(widget.size * 0.19),
                      child: Hero(
                        tag: 'name-${n.n}',
                        child: NameGradient(
                          colors: hue,
                          shift: widget.spin.value * 4 % 1,
                          child: FitText(nameDisplay(n),
                              key: Key('names-big-${n.n}'),
                              alignment: Alignment.center,
                              style: TextStyle(
                                  fontFamily: AyahFont.kfgqpcHafs.family, fontSize: 72, height: 1.7, color: Colors.white)),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
