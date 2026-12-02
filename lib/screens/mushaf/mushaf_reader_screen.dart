// قارئ "مصحفي" (يوم 11): 604 صفحة بـ PageView (اتجاه عربي: الصفحة الجاية من
// الشمال)، بتنبني lazy (الظاهرة + وحدة جنبها بس). فوق: رجوع، أسهم الصفحة
// الجاية/اللي قبل، زر رقم الصفحة (اختيار صفحة أو سورة أو جزء)، وحفظ مكان القراءة.
// تحت (2026-12-01): مفتاح الوضع الليلي/النهاري، وزرّا تكبير وتصغير الخط ([MushafZoom])
// لكل اتجاه على حدة (بالعرض يبدأ مكبّرًا)، والصفحة المكبّرة تنسحب للأعلى والأسفل.
import '../../usage/usage_tracker.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../mushaf/mushaf_data.dart';
import '../../mushaf/mushaf_repository.dart';
import '../../overlay/ayah_font.dart';
import '../../ui/app_settings.dart';
import '../../ui/app_theme.dart';
import '../../ui/ayah_widgets.dart';
import 'ayah_actions_sheet.dart';
import 'mushaf_fit.dart';
import 'mushaf_page_view.dart';
import '../../l10n/strings.dart';

class MushafReaderScreen extends StatefulWidget {
  final MushafIndex index;
  final int initialPage;

  /// آية بتتعلّم لما تنفتح الصفحة (من البحث).
  final ({int surah, int ayah})? highlight;

  const MushafReaderScreen({super.key, required this.index, required this.initialPage, this.highlight});

  @override
  State<MushafReaderScreen> createState() => _MushafReaderScreenState();
}

class _MushafReaderScreenState extends State<MushafReaderScreen>
    with WidgetsBindingObserver, UsageTracking<MushafReaderScreen> {
  @override
  String get usageFeature => 'mushaf';

  late final PageController _pc =
      PageController(initialPage: widget.initialPage.clamp(1, widget.index.pageCount) - 1);
  late final ValueNotifier<int> _page = ValueNotifier(widget.initialPage.clamp(1, widget.index.pageCount));
  ({int surah, int ayah})? _selected;
  Timer? _clearHighlight;
  Size? _viewport; // مساحة الصفحات (لتجهيز حجم الخط مسبقًا)
  final ValueNotifier<Size?> _vp = ValueNotifier(null); // نفسها، لشريط التكبير

  MushafRepository get _repo => MushafRepository.instance;

  @override
  void initState() {
    super.initState();
    _selected = widget.highlight;
    if (_selected != null) {
      _clearHighlight = Timer(const Duration(milliseconds: 2600), () {
        if (mounted) setState(() => _selected = null);
      });
    }
    _repo.visit(_page.value);
  }

  @override
  void dispose() {
    _clearHighlight?.cancel();
    MushafFit.cancel();
    MushafFit.scrolling = false;
    _repo.flush();
    _pc.dispose();
    _page.dispose();
    _vp.dispose();
    super.dispose();
  }

  /// يجهّز حجم خط الصفحات القريبة بأوقات الفراغ (بدون حجب أي حركة)، فلما يصل
  /// القارئ لصفحة جديدة يكون الحساب جاهزًا ولا يتقطّع التقليب.
  void _prefetch() {
    final v = _viewport;
    if (v == null) return;
    final box = MushafPageView.fitBox(v.width, v.height);
    MushafFit.prefetchAround(widget.index, _page.value, box.w, box.h);
  }

  void _goTo(int page, {bool animate = true}) {
    final p = page.clamp(1, widget.index.pageCount);
    HapticFeedback.selectionClick();
    if (animate && (p - _page.value).abs() <= 2) {
      _pc.animateToPage(p - 1, duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic);
    } else {
      _pc.jumpToPage(p - 1);
    }
  }

  /// حجم الصفحة الكاملة للصفحة الحالية (مخزّن غالبًا، فالحساب فوري).
  double? _fitNow() {
    final v = _viewport;
    if (v == null) return null;
    final box = MushafPageView.fitBox(v.width, v.height);
    return MushafFit.sizeFor(widget.index, _page.value, box.w, box.h);
  }

  bool get _landscape => MediaQuery.orientationOf(context) == Orientation.landscape;

  void _setZoom(double v) {
    HapticFeedback.selectionClick();
    AppSettings.setMushafZoom(v, landscape: _landscape);
  }

  Future<void> _onAyah(MushafAyah a) async {
    HapticFeedback.selectionClick();
    _clearHighlight?.cancel();
    setState(() => _selected = (surah: a.surah, ayah: a.ayah));
    await showAyahActions(context, index: widget.index, ayah: a);
    if (mounted) setState(() => _selected = null);
  }

  Future<void> _toggleSave() async {
    final b = _repo.bookmarks.value;
    final here = _page.value;
    if (b.savedPage == here) {
      await _repo.clearSaved();
      _toast(context.tr('mushaf.markRemoved'));
    } else {
      await _repo.savePage(here);
      HapticFeedback.mediumImpact();
      if (mounted) _toast(context.tr('mushaf.saved', {'p': here}));
    }
  }

  void _toast(String m) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m), duration: const Duration(milliseconds: 1500)));
  }

  Future<void> _openPicker() async {
    final page = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      // المصحف يبقى من اليمين لليسار دائمًا (مثل المصحف المطبوع).
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: MushafJumpPanel(index: widget.index, current: _page.value),
      ),
    );
    if (page != null && mounted) _goTo(page, animate: false);
  }

  @override
  Widget build(BuildContext context) {
    // القارئ يبقى RTL في كل لغات الواجهة: التقليب والأسهم مثل المصحف المطبوع.
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
      body: AyahBackground(
        pattern: false,
        child: SafeArea(
          child: Column(
            children: [
              ValueListenableBuilder<int>(
                valueListenable: _page,
                builder: (_, page, __) => _TopBar(
                  index: widget.index,
                  page: page,
                  onClose: () => Navigator.of(context).maybePop(),
                  onPrev: page > 1 ? () => _goTo(page - 1) : null,
                  onNext: page < widget.index.pageCount ? () => _goTo(page + 1) : null,
                  onPicker: _openPicker,
                  onSave: _toggleSave,
                ),
              ),
              Expanded(
                child: LayoutBuilder(builder: (context, box) {
                  // مساحة الصفحة الواحدة = المساحة ناقص الحشوة (12+12 أفقيًا، 6+14 عموديًا).
                  final vp = Size(box.maxWidth - 24, box.maxHeight - 20);
                  if (_viewport != vp) {
                    _viewport = vp;
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (!mounted) return;
                      _vp.value = vp;
                      _prefetch();
                    });
                  }
                  return NotificationListener<ScrollNotification>(
                    // أثناء السحب والتقليب (والسحب العمودي للصفحة المكبّرة) لا نجهّز
                    // شيئًا: كل الإطارات للحركة.
                    onNotification: (n) {
                      if (n.depth > 1) return false;
                      if (n is ScrollStartNotification) MushafFit.scrolling = true;
                      if (n is ScrollEndNotification) MushafFit.scrolling = false;
                      return false;
                    },
                    child: ValueListenableBuilder<double>(
                      valueListenable: AppSettings.mushafZoom(landscape: _landscape),
                      builder: (_, zoom, __) => PageView.builder(
                        controller: _pc,
                        // الاتجاه العربي: Directionality(rtl) فوق، فالصفحة الجاية من الشمال.
                        physics: const _MushafPagePhysics(),
                        itemCount: widget.index.pageCount,
                        allowImplicitScrolling: true,
                        onPageChanged: (i) {
                          _page.value = i + 1;
                          _repo.visit(i + 1);
                          UsageTracker.instance.pageRead(i + 1);
                          _prefetch();
                        },
                        // الحشوة داخل الصفحة (ضمن منطقة السحب)، فالسحب للأعلى والأسفل
                        // بعد التكبير يعمل من أي مكان.
                        itemBuilder: (_, i) => RepaintBoundary(
                          child: MushafPageView(
                            index: widget.index,
                            pageNumber: i + 1,
                            zoomSize: zoom,
                            padding: const EdgeInsets.fromLTRB(12, 6, 12, 14),
                            selected: _selected != null &&
                                    widget.index.page(i + 1).contains(_selected!.surah, _selected!.ayah)
                                ? _selected
                                : null,
                            onAyahTap: _onAyah,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
              // الشريط السفلي: الوضع الليلي/النهاري + التكبير والتصغير.
              ListenableBuilder(
                listenable: Listenable.merge([_page, _vp, AppSettings.mushafZoom(landscape: _landscape)]),
                builder: (context, _) {
                  final fit = _fitNow();
                  final chosen = AppSettings.mushafZoom(landscape: _landscape).value;
                  return _BottomBar(
                    fit: fit,
                    chosen: chosen,
                    onZoom: _setZoom,
                    showHint: !_landscape && (fit == null || !MushafZoom.isZoomed(fit, chosen)),
                  );
                },
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

/// فيزياء تقليب الصفحات: نابض أنعم وأطول قليلًا من الافتراضي (استقرار بلا ارتجاج)،
/// وعتبة سرعة أخفّ ليكفي دفعة خفيفة لتقليب الصفحة.
class _MushafPagePhysics extends PageScrollPhysics {
  const _MushafPagePhysics({super.parent});

  @override
  _MushafPagePhysics applyTo(ScrollPhysics? ancestor) => _MushafPagePhysics(parent: buildParent(ancestor));

  @override
  SpringDescription get spring => SpringDescription.withDampingRatio(mass: 0.6, stiffness: 85, ratio: 1.0);

  @override
  double get minFlingVelocity => 60;
}

/// شريط القارئ السفلي: مفتاح الوضع الليلي/النهاري، وزرّا التكبير والتصغير بينهما
/// النسبة الحالية (الضغط عليها يعيد الصفحة كاملة).
class _BottomBar extends StatelessWidget {
  final double? fit;
  final double chosen;
  final ValueChanged<double> onZoom;
  final bool showHint;
  const _BottomBar({required this.fit, required this.chosen, required this.onZoom, required this.showHint});

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final f = fit;
    final zoomIn = f == null ? null : MushafZoom.zoomIn(f, chosen);
    final zoomOut = f == null ? null : MushafZoom.zoomOut(f, chosen);
    final zoomed = f != null && MushafZoom.isZoomed(f, chosen);
    Widget btn(IconData icon, String tip, double? to, Key key) => IconButton(
          key: key,
          tooltip: tip,
          onPressed: to == null ? null : () => onZoom(to),
          visualDensity: VisualDensity.compact,
          icon: Icon(icon, size: 24, color: to == null ? p.textMuted.withValues(alpha: 0.35) : AyahColors.gold),
        );
    final label = !zoomed
        ? context.tr('mushaf.zoomFit')
        : context.tr('mushaf.zoomPct', {'n': MushafZoom.percent(f, chosen)});
    final zoomGroup = Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(
        color: p.dark ? const Color(0x33000000) : const Color(0x14000000),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: p.cardBorder.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(Icons.zoom_out_rounded, context.tr('mushaf.zoomOut'), zoomOut, const ValueKey('mushaf-zoom-out')),
          Tooltip(
            message: context.tr('mushaf.zoomReset'),
            child: InkWell(
              key: const ValueKey('mushaf-zoom-reset'),
              borderRadius: BorderRadius.circular(16),
              onTap: zoomed ? () => onZoom(0) : null,
              child: SizedBox(
                width: 84,
                height: 36,
                child: Center(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    child: FitText(label,
                        key: ValueKey(label),
                        alignment: Alignment.center,
                        style: TextStyle(
                            fontFamily: kUiFont, fontSize: 13, fontWeight: FontWeight.w600, color: p.accentText)),
                  ),
                ),
              ),
            ),
          ),
          btn(Icons.zoom_in_rounded, context.tr('mushaf.zoomIn'), zoomIn, const ValueKey('mushaf-zoom-in')),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: showHint
                ? Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(context.tr('mushaf.tapHint'),
                        textAlign: TextAlign.center,
                        style: TextStyle(fontFamily: kUiFont, fontSize: 11.5, color: p.textMuted)),
                  )
                : const SizedBox(width: double.infinity),
          ),
          Row(
            children: [
              ValueListenableBuilder<bool>(
                valueListenable: AppSettings.dark,
                builder: (_, dark, __) => ThemeModeToggle(dark: dark, onChanged: AppSettings.setDark, compact: true),
              ),
              const SizedBox(width: 8),
              Expanded(child: Center(child: zoomGroup)),
            ],
          ),
        ],
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  final MushafIndex index;
  final int page;
  final VoidCallback onClose;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final VoidCallback onPicker;
  final VoidCallback onSave;
  const _TopBar({
    required this.index,
    required this.page,
    required this.onClose,
    required this.onPrev,
    required this.onNext,
    required this.onPicker,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final s = index.surahAtPage(page);
    final juz = index.page(page).juz;
    Widget arrow(IconData icon, String tip, VoidCallback? on) => IconButton(
          tooltip: tip,
          onPressed: on,
          icon: Icon(icon, size: 30, color: on == null ? p.textMuted.withValues(alpha: 0.4) : AyahColors.gold),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
      child: Row(
        children: [
          IconButton(
            tooltip: context.tr('mushaf.backToIndex'),
            onPressed: onClose,
            icon: Icon(Icons.close_rounded, color: p.text),
          ),
          // السهم لليمين = الصفحة اللي قبل، والشمال = الجاية (زي تقليب المصحف).
          // (أيقونات chevron بتنقلب لحالها بالواجهة العربية.)
          arrow(Icons.chevron_left_rounded, context.tr('mushaf.prevPage'), onPrev),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: onPicker,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FitText(s.fullName,
                        alignment: Alignment.center,
                        style: TextStyle(fontFamily: kMushafFont, fontSize: 19, height: 1.35, color: p.text)),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(context.tr('mushaf.pageJuz', {'p': page, 'j': juz}),
                              style: TextStyle(fontFamily: kUiFont, fontSize: 12, color: p.accentText)),
                          Icon(Icons.expand_more_rounded, size: 18, color: p.accentText),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          arrow(Icons.chevron_right_rounded, context.tr('mushaf.nextPage'), onNext),
          ValueListenableBuilder(
            valueListenable: MushafRepository.instance.bookmarks,
            builder: (_, b, __) {
              final saved = b.savedPage == page;
              return IconButton(
                tooltip: saved ? context.tr('mushaf.unmark') : context.tr('mushaf.saveHere'),
                onPressed: onSave,
                icon: Icon(saved ? Icons.bookmark_rounded : Icons.bookmark_add_outlined,
                    color: saved ? AyahColors.gold : p.text),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// اختيار الصفحة (سلايدر) أو السورة أو الجزء. بترجّع رقم الصفحة.
class MushafJumpPanel extends StatefulWidget {
  final MushafIndex index;
  final int current;
  const MushafJumpPanel({super.key, required this.index, required this.current});

  @override
  State<MushafJumpPanel> createState() => _MushafJumpPanelState();
}

class _MushafJumpPanelState extends State<MushafJumpPanel> {
  late double _v = widget.current.toDouble();
  int _tab = 0;

  /// أول صفحة بكل جزء.
  late final List<int> _juzStart = () {
    final out = List<int>.filled(31, 0);
    for (final pg in widget.index.pages) {
      if (out[pg.juz] == 0) out[pg.juz] = pg.number;
      for (final a in pg.ayahs) {
        if (out[a.juz] == 0) out[a.juz] = pg.number;
      }
    }
    return out;
  }();

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final h = MediaQuery.sizeOf(context).height;
    final page = _v.round();
    return SizedBox(
      height: h * 0.72,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: SegmentedButton<int>(
              segments: [
                ButtonSegment(value: 0, label: Text(context.tr('mushaf.page'))),
                ButtonSegment(value: 1, label: Text(context.tr('mushaf.tabSurah'))),
                ButtonSegment(value: 2, label: Text(context.tr('mushaf.tabJuz'))),
              ],
              selected: {_tab},
              onSelectionChanged: (s) => setState(() => _tab = s.first),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: switch (_tab) {
              0 => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    children: [
                      const SizedBox(height: 18),
                      Text(context.strings.digits('$page'),
                          style: TextStyle(
                              fontFamily: kUiFont, fontSize: 54, fontWeight: FontWeight.w700, color: AyahColors.gold)),
                      Text(widget.index.surahAtPage(page).fullName,
                          style: TextStyle(fontFamily: kMushafFont, fontSize: 22, color: p.text, height: 1.4)),
                      Text(context.tr('mushaf.juz', {'n': widget.index.page(page).juz}),
                          style: TextStyle(fontFamily: kUiFont, fontSize: 13, color: p.textMuted)),
                      const SizedBox(height: 16),
                      Directionality(
                        textDirection: TextDirection.rtl,
                        child: Slider(
                          min: 1,
                          max: widget.index.pageCount.toDouble(),
                          divisions: widget.index.pageCount - 1,
                          value: _v,
                          onChanged: (v) {
                            if (v.round() != _v.round()) HapticFeedback.selectionClick();
                            setState(() => _v = v);
                          },
                        ),
                      ),
                      const Spacer(),
                      GoldButton(
                        label: context.tr('mushaf.goToPage', {'p': page}),
                        icon: Icons.menu_book_rounded,
                        onPressed: () => Navigator.pop(context, page),
                      ),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              1 => ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                  itemCount: widget.index.surahs.length,
                  itemBuilder: (_, i) {
                    final s = widget.index.surahs[i];
                    return ListTile(
                      leading: Text(context.strings.digits('${s.number}'),
                          style: TextStyle(fontFamily: kUiFont, fontSize: 14, color: p.accentText)),
                      title: Text(s.name, style: TextStyle(fontFamily: kMushafFont, fontSize: 20, color: p.text)),
                      trailing: Text(context.tr('mushaf.pShort', {'p': s.startPage}),
                          style: TextStyle(fontFamily: kUiFont, fontSize: 12, color: p.textMuted)),
                      onTap: () => Navigator.pop(context, s.startPage),
                    );
                  },
                ),
              _ => GridView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 5, mainAxisSpacing: 10, crossAxisSpacing: 10),
                  itemCount: 30,
                  itemBuilder: (_, i) {
                    final j = i + 1;
                    final cur = widget.index.page(widget.current).juz == j;
                    return InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => Navigator.pop(context, _juzStart[j] == 0 ? 1 : _juzStart[j]),
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          gradient: cur ? AyahColors.goldGradient : null,
                          border: Border.all(color: AyahColors.gold.withValues(alpha: 0.5)),
                        ),
                        child: Text(context.strings.digits('$j'),
                            style: TextStyle(
                                fontFamily: kUiFont,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: cur ? AyahColors.ink : p.text)),
                      ),
                    );
                  },
                ),
            },
          ),
        ],
      ),
    );
  }
}
