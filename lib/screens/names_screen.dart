// أسماء الله الحسنى (طلب أنس 2026-12-02): بطاقة بالرئيسية (اسم اليوم)، وصفحة شبكة
// الأسماء مع بحث، وصفحة اسم بتقليب أفقي ومعنى بلغة الواجهة، ونسخ ومشاركة.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/strings.dart';
import '../names/names_data.dart';
import '../overlay/ayah_font.dart';
import '../platform/text_share.dart';
import '../ui/app_theme.dart';
import '../ui/ayah_widgets.dart';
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
        return GlassCard(
          key: const Key('home-names-card'),
          onTap: () {
            HapticFeedback.selectionClick();
            Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => NamesScreen(dataForTest: widget.dataForTest)));
          },
          child: Row(
            children: [
              Container(
                width: 72,
                height: 72,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: p.accent, width: 1.6),
                  color: p.accent.withValues(alpha: 0.12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 400),
                    child: today == null
                        ? Icon(Icons.auto_awesome_rounded, color: p.accentText, size: 30)
                        : FitText(today.ar,
                            key: Key('home-names-today-${today.n}'),
                            alignment: Alignment.center,
                            style: TextStyle(fontFamily: AyahFont.amiriQuran.family, fontSize: 28, color: p.accentText)),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.tr('names.title'),
                        style: TextStyle(fontFamily: kUiFont, fontSize: 21, fontWeight: FontWeight.w700, color: p.text)),
                    const SizedBox(height: 4),
                    Text(
                        today == null
                            ? context.tr('names.cardSub')
                            : '${context.tr('names.ofDay')}: ${context.appLang == AppLang.ar ? today.ar : today.tr}',
                        style: TextStyle(fontFamily: kUiFont, fontSize: 13, height: 1.4, color: p.textMuted)),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: p.accentText, size: 28),
            ],
          ),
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
                            Text(today.ar,
                                style: TextStyle(fontFamily: AyahFont.amiriQuran.family, fontSize: 30, color: p.accentText)),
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

class _NameTile extends StatelessWidget {
  final NameEntry entry;
  final VoidCallback onTap;
  const _NameTile({required this.entry, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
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
        padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(AppStrings.of(context).digits('${entry.n}'),
                style: TextStyle(fontFamily: kUiFont, fontSize: 11, color: p.textMuted)),
            Expanded(
              child: Center(
                child: FitText(entry.ar,
                    alignment: Alignment.center,
                    style: TextStyle(fontFamily: AyahFont.amiriQuran.family, fontSize: 26, color: p.accentText)),
              ),
            ),
            FitText(entry.tr,
                alignment: Alignment.center,
                style: TextStyle(fontFamily: kUiFont, fontSize: 11.5, color: p.textMuted)),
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

  @override
  State<NameDetailScreen> createState() => _NameDetailScreenState();
}

class _NameDetailScreenState extends State<NameDetailScreen> with WidgetsBindingObserver, UsageTracking<NameDetailScreen> {
  @override
  String get usageFeature => 'names';

  late final PageController _pc = PageController(initialPage: widget.initial);
  late int _page = widget.initial;

  @override
  void dispose() {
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
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(28, 24, 28, 90),
                    child: Center(
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 230,
                              height: 230,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: p.accent, width: 2),
                                gradient: RadialGradient(colors: [p.accent.withValues(alpha: 0.22), Colors.transparent]),
                              ),
                              padding: const EdgeInsets.all(22),
                              child: FitText(n.ar,
                                  key: Key('names-big-${n.n}'),
                                  alignment: Alignment.center,
                                  style: TextStyle(fontFamily: AyahFont.amiriQuran.family, fontSize: 64, color: p.accentText)),
                            ),
                            const SizedBox(height: 20),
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
                      ),
                    ),
                  );
                },
              ),
              Positioned(
                left: 24,
                right: 24,
                bottom: 20,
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
