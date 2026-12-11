// الأدعية (طلب أنس 2026-12-02): بطاقة بالرئيسية تفتح صفحة بخانات (صلاة، سفر،
// طعام…)، وكل خانة تفتح أدعيتها مجمّعة بحسب فصول «حصن المسلم» مع ترجمة بلغة
// الواجهة ومصدر الحديث، وعدّاد لما يُكرَّر. كل نصوص الواجهة من جدول اللغات.
import '../usage/usage_tracker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../duas/duas_data.dart';
import '../l10n/strings.dart';
import '../l10n/surah_names.dart';
import '../overlay/ayah_font.dart';
import '../platform/text_share.dart';
import '../ui/app_theme.dart';
import '../ui/ayah_widgets.dart';
import '../ui/pinned_counter.dart';

/// أيقونة الخانة من اسمها بملف البيانات.
IconData duaCategoryIcon(String name) => switch (name) {
      'mosque' => Icons.mosque_rounded,
      'call' => Icons.record_voice_over_rounded,
      'water' => Icons.water_drop_rounded,
      'compass' => Icons.explore_rounded,
      'kaaba' => Icons.directions_walk_rounded,
      'bed' => Icons.bedtime_rounded,
      'plane' => Icons.flight_rounded,
      'home' => Icons.home_rounded,
      'food' => Icons.restaurant_rounded,
      'people' => Icons.groups_rounded,
      'heart' => Icons.favorite_rounded,
      'wallet' => Icons.account_balance_wallet_rounded,
      'health' => Icons.healing_rounded,
      'shield' => Icons.shield_rounded,
      'grave' => Icons.local_florist_rounded,
      'cloud' => Icons.cloud_rounded,
      'star' => Icons.auto_awesome_rounded,
      'repent' => Icons.replay_circle_filled_rounded,
      _ => Icons.volunteer_activism_rounded,
    };

/// تصغير لطيف عند الضغط (بلا مزاحمة لنقرة البطاقة نفسها).
class _PressScale extends StatefulWidget {
  final Widget child;
  const _PressScale({required this.child});

  @override
  State<_PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<_PressScale> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (_) => _set(true),
        onPointerUp: (_) => _set(false),
        onPointerCancel: (_) => _set(false),
        child: AnimatedScale(
          scale: _down ? 0.97 : 1,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      );
}

/// دخول متتابع: تلاشٍ مع انزلاق من الأسفل.
class _Entrance extends StatelessWidget {
  final Animation<double> animation;
  final Widget child;
  const _Entrance({required this.animation, required this.child});

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween<Offset>(begin: const Offset(0, 0.18), end: Offset.zero).animate(animation),
          child: child,
        ),
      );
}

/// شعار الأدعية: يدان تحملان قلبًا داخل حلقة ذهبية.
class _DuasEmblem extends StatelessWidget {
  final double size;
  const _DuasEmblem({required this.size});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AyahColors.deep,
          border: Border.all(color: AyahColors.gold, width: 2),
          boxShadow: [BoxShadow(color: AyahColors.gold.withValues(alpha: 0.28), blurRadius: 14)],
        ),
        child: Icon(Icons.volunteer_activism_rounded, size: size * 0.5, color: AyahColors.gold),
      );
}

/// بطاقة "الأدعية" بالرئيسية.
class DuasFeatureCard extends StatelessWidget {
  const DuasFeatureCard({super.key});

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return _PressScale(
      child: GlassCard(
        key: const ValueKey('home-duas-card'),
        padding: const EdgeInsets.fromLTRB(18, 18, 16, 18),
        onTap: () => Navigator.of(context).push(_fadeScaleRoute(const DuasScreen())),
        child: Row(
          children: [
            const _DuasEmblem(size: 72),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.tr('duas.title'),
                      style: TextStyle(
                          fontFamily: kUiFont,
                          fontSize: 21,
                          height: 1.3,
                          fontWeight: FontWeight.w700,
                          color: p.text)),
                  const SizedBox(height: 6),
                  Text(context.tr('duas.desc'),
                      style: TextStyle(
                          fontFamily: kUiFont, fontSize: 13, height: 1.45, color: p.textMuted)),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Icon(Icons.chevron_right_rounded, color: p.accentText, size: 28),
          ],
        ),
      ),
    );
  }
}

/// انتقال بتلاشٍ وتكبير خفيف.
PageRoute<void> _fadeScaleRoute(Widget page) => PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 340),
      reverseTransitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (_, __, ___) => page,
      transitionsBuilder: (_, anim, __, child) {
        final c = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: c,
          child: ScaleTransition(scale: Tween<double>(begin: 0.96, end: 1).animate(c), child: child),
        );
      },
    );

/// صفحة خانات الأدعية.
class DuasScreen extends StatefulWidget {
  final DuasData? dataForTest;
  const DuasScreen({super.key, this.dataForTest});

  @override
  State<DuasScreen> createState() => _DuasScreenState();
}

class _DuasScreenState extends State<DuasScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver, UsageTracking<DuasScreen> {
  @override
  String get usageFeature => 'duas';

  late final Future<DuasData> _data =
      widget.dataForTest != null ? Future.value(widget.dataForTest) : DuasRepository.instance.load();
  late final AnimationController _enter =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..forward();

  @override
  void dispose() {
    _enter.dispose();
    super.dispose();
  }

  Animation<double> _stagger(int i, int n) {
    final start = (i / (n + 4)).clamp(0.0, 0.7);
    final end = (start + 0.35).clamp(0.0, 1.0);
    return CurvedAnimation(parent: _enter, curve: Interval(start, end, curve: Curves.easeOutCubic));
  }

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: Text(context.tr('duas.title'))),
      body: AyahBackground(
        child: SafeArea(
          child: FutureBuilder<DuasData>(
            future: _data,
            builder: (context, snap) {
              if (snap.hasError) {
                return Center(
                    child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(context.tr('common.error', {'e': '${snap.error}'}),
                      textAlign: TextAlign.center,
                      style: TextStyle(fontFamily: kUiFont, color: p.textMuted)),
                ));
              }
              if (!snap.hasData) return const Center(child: GoldLoader());
              final cats = snap.data!.categories;
              return ListView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                    child: Text(context.tr('duas.choose'),
                        style: TextStyle(
                            fontFamily: kUiFont,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: p.textMuted)),
                  ),
                  LayoutBuilder(builder: (context, box) {
                    const gap = 12.0;
                    final w = (box.maxWidth - gap) / 2;
                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        for (var i = 0; i < cats.length; i++)
                          SizedBox(
                            width: w,
                            child: _Entrance(
                              animation: _stagger(i, cats.length),
                              child: _CategoryTile(category: cats[i]),
                            ),
                          ),
                      ],
                    );
                  }),
                  const SizedBox(height: 20),
                  Text(context.tr('duas.credit'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontFamily: kUiFont, fontSize: 12, height: 1.5, color: p.textMuted)),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  final DuaCategory category;
  const _CategoryTile({required this.category});

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return _PressScale(
      child: GlassCard(
        key: ValueKey('dua-cat-${category.id}'),
        padding: const EdgeInsets.fromLTRB(12, 18, 12, 16),
        radius: 22,
        onTap: () => Navigator.of(context).push(_fadeScaleRoute(DuaCategoryScreen(category: category))),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AyahColors.deep,
                border: Border.all(color: AyahColors.gold, width: 1.6),
              ),
              child: Icon(duaCategoryIcon(category.icon), color: AyahColors.gold, size: 28),
            ),
            const SizedBox(height: 12),
            Text(context.tr('duas.cat.${category.id}'),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontFamily: kUiFont,
                    fontSize: 16,
                    height: 1.3,
                    fontWeight: FontWeight.w700,
                    color: p.text)),
            const SizedBox(height: 4),
            Text(context.tr('duas.count', {'n': category.count}),
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: kUiFont, fontSize: 12, color: p.textMuted)),
          ],
        ),
      ),
    );
  }
}

/// نص النسخ والمشاركة للدعاء.
String duaShareText(DuaItem d, AppLang lang, {required String sourceLabel, String? quranRef}) {
  if (d.quran) {
    final t = lang == AppLang.ar ? null : d.translation(lang.code);
    return [
      '﴿${d.ar}﴾${quranRef == null ? '' : ' [$quranRef]'}',
      if (t != null) t,
    ].join('\n\n');
  }
  final t = lang == AppLang.ar ? null : d.translation(lang.code);
  final ref = d.reference(lang.code);
  return [
    d.ar,
    if (t != null) t,
    if (ref != null) '$sourceLabel: $ref',
  ].join('\n\n');
}

/// أدعية خانة واحدة، مجمّعة بحسب فصول «حصن المسلم».
class DuaCategoryScreen extends StatefulWidget {
  final DuaCategory category;
  const DuaCategoryScreen({super.key, required this.category});

  @override
  State<DuaCategoryScreen> createState() => _DuaCategoryScreenState();
}

class _DuaCategoryScreenState extends State<DuaCategoryScreen>
    with WidgetsBindingObserver, UsageTracking<DuaCategoryScreen> {
  @override
  String get usageFeature => 'duas';

  final Map<String, int> _counts = {};
  late final Set<String> _open;
  int _taps = 0;

  /// يوم 14 (طلب أنس): عدّاد ثابت يلحقك لما تنزل، مثل أذكار الصباح والمساء.
  final ScrollController _scroll = ScrollController();
  final ValueNotifier<bool> _pinned = ValueNotifier(false);

  static const String _quranKey = 'quran';

  List<String> get _sectionKeys => [
        for (final g in widget.category.groups) 'g${g.id}',
        if (widget.category.quranItems.isNotEmpty) _quranKey,
      ];

  @override
  void initState() {
    super.initState();
    final keys = _sectionKeys;
    // خانة بفصل واحد: مفتوح. غير ذلك: الفصل الأول مفتوح والبقية مطوية.
    _open = {if (keys.isNotEmpty) keys.first};
    _scroll.addListener(() {
      final far = _scroll.hasClients && _scroll.offset > 120;
      if (far != _pinned.value) _pinned.value = far;
    });
    if (widget.category.quranItems.isNotEmpty && !SurahNames.instance.isLoaded) {
      SurahNames.instance.ensureLoaded().then((_) {
        if (mounted) setState(() {});
      }).catchError((_) {});
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    _pinned.dispose();
    super.dispose();
  }

  List<DuaItem> get _all => [
        for (final g in widget.category.groups) ...g.items,
        ...widget.category.quranItems,
      ];

  void _tap(DuaItem d) {
    final c = _counts[d.id] ?? 0;
    setState(() {
      _taps++;
      if (d.repeat == 1) {
        _counts[d.id] = c >= 1 ? 0 : 1;
      } else if (c < d.repeat) {
        _counts[d.id] = c + 1;
      } else {
        _counts[d.id] = 0;
      }
    });
    if ((_counts[d.id] ?? 0) >= d.repeat) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.selectionClick();
    }
  }

  String? _quranRef(DuaItem d, AppStrings s) {
    if (!d.quran) return null;
    final n = d.surah!;
    final name = SurahNames.instance.name(n, s.lang) ?? s.digits('$n');
    final a = d.toAyah == null || d.toAyah == d.ayah ? '${d.ayah}' : '${d.ayah}–${d.toAyah}';
    return s.t('duas.quranRef', {'name': name, 'a': s.digits(a)});
  }

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final s = AppStrings.of(context);
    final lang = s.lang;
    final cat = widget.category;
    final all = _all;
    final done = all.where((d) => (_counts[d.id] ?? 0) >= d.repeat).length;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(context.tr('duas.cat.${cat.id}')),
        actions: [
          IconButton(
            key: const ValueKey('duas-reset'),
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
          child: Stack(children: [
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
                    Text(context.tr('adhkar.progress', {'done': done, 'total': all.length}),
                        style: TextStyle(
                            fontFamily: kUiFont, fontWeight: FontWeight.w600, color: p.text)),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(end: all.isEmpty ? 0 : done / all.length),
                        duration: const Duration(milliseconds: 350),
                        curve: Curves.easeOutCubic,
                        builder: (context, v, _) => LinearProgressIndicator(
                          value: v,
                          minHeight: 6,
                          color: AyahColors.gold,
                          backgroundColor: p.cardBorder.withValues(alpha: 0.3),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(context.tr('duas.tapHint'),
                        style: TextStyle(
                            fontFamily: kUiFont, fontSize: 12.5, height: 1.4, color: p.textMuted)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              for (final g in cat.groups)
                _Section(
                  key: ValueKey('dua-group-${g.id}'),
                  id: 'g${g.id}',
                  title: g.title(lang.code),
                  count: g.items.length,
                  open: _open.contains('g${g.id}'),
                  onToggle: () => setState(() {
                    final k = 'g${g.id}';
                    _open.contains(k) ? _open.remove(k) : _open.add(k);
                  }),
                  children: [
                    for (final d in g.items) _card(d, s, p),
                  ],
                ),
              if (cat.quranItems.isNotEmpty)
                _Section(
                  key: const ValueKey('dua-group-quran'),
                  id: _quranKey,
                  title: context.tr('duas.quranic'),
                  count: cat.quranItems.length,
                  open: _open.contains(_quranKey),
                  onToggle: () => setState(() {
                    _open.contains(_quranKey) ? _open.remove(_quranKey) : _open.add(_quranKey);
                  }),
                  children: [
                    for (final d in cat.quranItems) _card(d, s, p),
                  ],
                ),
            ],
          ),
          // يوم 14: العدّاد الثابت (نفس أذكار الصباح والمساء).
          PinnedProgressOverlay(pinned: _pinned, done: done, total: all.length, taps: _taps),
          ]),
        ),
      ),
    );
  }

  Widget _card(DuaItem d, AppStrings s, AyahPalette p) {
    final qRef = _quranRef(d, s);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: _DuaCard(
        dua: d,
        count: _counts[d.id] ?? 0,
        lang: s.lang,
        digits: s.digits,
        quranRef: qRef,
        sourceLabel: s.t('duas.source'),
        onTap: () => _tap(d),
      ),
    );
  }
}

/// عنوان فصل قابل للطيّ والفتح بحركة ناعمة.
class _Section extends StatelessWidget {
  final String id;
  final String title;
  final int count;
  final bool open;
  final VoidCallback onToggle;
  final List<Widget> children;
  const _Section({
    super.key,
    required this.id,
    required this.title,
    required this.count,
    required this.open,
    required this.onToggle,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final digits = AppStrings.of(context).digits;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _PressScale(
            child: GlassCard(
              key: ValueKey('dua-header-$id'),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              radius: 20,
              highlight: open,
              onTap: onToggle,
              child: Row(
                children: [
                  Expanded(
                    child: Text(title,
                        style: TextStyle(
                            fontFamily: kUiFont,
                            fontSize: 16.5,
                            height: 1.35,
                            fontWeight: FontWeight.w700,
                            color: p.text)),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: p.cardBorder),
                    ),
                    child: Text(digits('$count'),
                        style: TextStyle(
                            fontFamily: kUiFont,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: p.accentText)),
                  ),
                  const SizedBox(width: 6),
                  AnimatedRotation(
                    turns: open ? 0.25 : 0,
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    child: Icon(Icons.chevron_right_rounded, color: p.accentText, size: 26),
                  ),
                ],
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: open
              ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)
              : const SizedBox(width: double.infinity),
        ),
        const SizedBox(height: 2),
      ],
    );
  }
}

class _DuaCard extends StatelessWidget {
  final DuaItem dua;
  final int count;
  final AppLang lang;
  final String Function(String) digits;
  final String? quranRef;
  final String sourceLabel;
  final VoidCallback onTap;
  const _DuaCard({
    required this.dua,
    required this.count,
    required this.lang,
    required this.digits,
    required this.quranRef,
    required this.sourceLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final finished = count >= dua.repeat;
    final translation = lang == AppLang.ar ? null : dua.translation(lang.code);
    final ref = dua.quran ? null : dua.reference(lang.code);
    final shareText = duaShareText(dua, lang, sourceLabel: sourceLabel, quranRef: quranRef);
    const font = AyahFont.amiriQuran;
    return GlassCard(
      key: ValueKey('dua-${dua.id}'),
      highlight: finished,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Directionality(
            textDirection: TextDirection.rtl,
            child: Text(dua.quran ? '﴿${font.prepare(dua.ar)}﴾' : dua.ar,
                textAlign: TextAlign.start,
                style: TextStyle(
                    fontFamily: font.family, fontSize: 22, height: 1.9, color: p.text)),
          ),
          if (translation != null) ...[
            const SizedBox(height: 10),
            Divider(height: 1, color: p.cardBorder.withValues(alpha: 0.5)),
            const SizedBox(height: 10),
            Text(translation,
                style: TextStyle(fontFamily: kUiFont, fontSize: 14, height: 1.55, color: p.textMuted)),
          ],
          if (quranRef != null) ...[
            const SizedBox(height: 10),
            Text(quranRef!,
                key: ValueKey('dua-quran-ref-${dua.id}'),
                style: TextStyle(
                    fontFamily: kUiFont,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: p.accentText)),
          ],
          if (ref != null) ...[
            const SizedBox(height: 10),
            Text(sourceLabel,
                style: TextStyle(
                    fontFamily: kUiFont,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: p.accentText)),
            const SizedBox(height: 2),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Text(ref,
                    key: ValueKey('dua-ref-${dua.id}'),
                    textAlign: TextAlign.left,
                    style: TextStyle(
                        fontFamily: kUiFont, fontSize: 12, height: 1.45, color: p.textMuted)),
              ),
            ),
          ],
          const SizedBox(height: 6),
          Row(
            children: [
              IconButton(
                key: ValueKey('dua-copy-${dua.id}'),
                tooltip: context.tr('mushaf.copy'),
                visualDensity: VisualDensity.compact,
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: shareText));
                  HapticFeedback.lightImpact();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(SnackBar(
                        duration: const Duration(seconds: 2),
                        content: Text(context.tr('mushaf.copied')),
                      ));
                  }
                },
                icon: Icon(Icons.copy_rounded, size: 20, color: p.accentText),
              ),
              IconButton(
                key: ValueKey('dua-share-${dua.id}'),
                tooltip: context.tr('export.share'),
                visualDensity: VisualDensity.compact,
                onPressed: () async {
                  final ok = await TextShare.share(shareText, title: context.tr('duas.title'));
                  if (!ok && context.mounted) {
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(SnackBar(
                        duration: const Duration(seconds: 2),
                        content: Text(context.tr('export.shareFail')),
                      ));
                  }
                },
                icon: Icon(Icons.share_rounded, size: 20, color: p.accentText),
              ),
              const Spacer(),
              AnimatedContainer(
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
                      if (dua.repeat > 1) const SizedBox(width: 6),
                    ],
                    if (dua.repeat > 1 || !finished)
                      Text(digits('$count / ${dua.repeat}'),
                          key: ValueKey('dua-count-${dua.id}'),
                          style: TextStyle(
                              fontFamily: kUiFont,
                              fontWeight: FontWeight.w700,
                              color: finished ? AyahColors.deep : p.accentText)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
