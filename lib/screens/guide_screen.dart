// دليل الصلاة والحج والعمرة (طلب أنس 2026-12-02): بطاقة بالرئيسية، وصفحة بأربعة أقسام
// (الوضوء، الصلاة، العمرة، الحج)، وكل قسم خط زمني متحرك بخطوات متسلسلة تُطوى وتُفتح،
// فيها الدعاء المستحب ومصدره، وتعليم الخطوات المنجزة مع شريط تقدّم.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../guide/guide_data.dart';
import '../l10n/strings.dart';
import '../overlay/ayah_font.dart';
import '../ui/app_theme.dart';
import '../ui/ayah_widgets.dart';
import '../usage/usage_tracker.dart';

IconData guideIcon(String sec) => switch (sec) {
      'wudu' => Icons.water_drop_rounded,
      'prayer' => Icons.self_improvement_rounded,
      'umrah' => Icons.mosque_rounded,
      'hajj' => Icons.terrain_rounded,
      _ => Icons.menu_book_rounded,
    };

// ───────────────────────── بطاقة الرئيسية ─────────────────────────

class GuideFeatureCard extends StatelessWidget {
  final GuideData? dataForTest;
  const GuideFeatureCard({super.key, this.dataForTest});

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return GlassCard(
      key: const Key('home-guide-card'),
      onTap: () {
        HapticFeedback.selectionClick();
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => GuideScreen(dataForTest: dataForTest)));
      },
      child: Row(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: p.accent, width: 1.6),
              color: p.accent.withValues(alpha: 0.12),
            ),
            child: Icon(Icons.mosque_rounded, color: p.accentText, size: 34),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr('guide.title'),
                    style: TextStyle(fontFamily: kUiFont, fontSize: 20, height: 1.3, fontWeight: FontWeight.w700, color: p.text)),
                const SizedBox(height: 4),
                Text(context.tr('guide.cardSub'),
                    style: TextStyle(fontFamily: kUiFont, fontSize: 13, height: 1.4, color: p.textMuted)),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: p.accentText, size: 28),
        ],
      ),
    );
  }
}

// ───────────────────────── الأقسام الأربعة ─────────────────────────

class GuideScreen extends StatefulWidget {
  final GuideData? dataForTest;
  const GuideScreen({super.key, this.dataForTest});

  @override
  State<GuideScreen> createState() => _GuideScreenState();
}

class _GuideScreenState extends State<GuideScreen> with WidgetsBindingObserver, UsageTracking<GuideScreen> {
  @override
  String get usageFeature => 'guide';

  late final Future<GuideData> _data =
      widget.dataForTest != null ? Future.value(widget.dataForTest) : GuideRepository.instance.load();

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: Text(context.tr('guide.title'))),
      body: AyahBackground(
        child: SafeArea(
          child: FutureBuilder<GuideData>(
            future: _data,
            builder: (context, snap) {
              final data = snap.data;
              if (data == null) return const Center(child: GoldLoader());
              return ListView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                children: [
                  for (var i = 0; i < data.sections.length; i++) ...[
                    _Entrance(
                      index: i,
                      child: _SectionTile(
                        section: data.sections[i],
                        count: data.of(data.sections[i]).length,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) => GuideSectionScreen(section: data.sections[i], steps: data.of(data.sections[i]))));
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  const SizedBox(height: 6),
                  Text(context.tr('guide.sources'),
                      key: const Key('guide-sources'),
                      style: TextStyle(fontFamily: kUiFont, fontSize: 12.5, height: 1.5, color: p.textMuted)),
                  const SizedBox(height: 6),
                  Text(context.tr('guide.disclaimer'),
                      style: TextStyle(fontFamily: kUiFont, fontSize: 12.5, height: 1.5, color: p.accentText)),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Entrance extends StatelessWidget {
  final int index;
  final Widget child;
  const _Entrance({required this.index, required this.child});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: 350 + index * 120),
        curve: Curves.easeOutCubic,
        builder: (_, t, c) => Opacity(opacity: t, child: Transform.translate(offset: Offset(0, 20 * (1 - t)), child: c)),
        child: child,
      );
}

class _SectionTile extends StatelessWidget {
  final String section;
  final int count;
  final VoidCallback onTap;
  const _SectionTile({required this.section, required this.count, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return GlassCard(
      key: Key('guide-sec-$section'),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(shape: BoxShape.circle, color: p.accent.withValues(alpha: 0.15)),
            child: Icon(guideIcon(section), color: p.accentText, size: 28),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr('guide.sec.$section'),
                    style: TextStyle(fontFamily: kUiFont, fontSize: 20, fontWeight: FontWeight.w700, color: p.text)),
                Text('${context.tr('guide.sec.$section.sub')} · ${context.tr('guide.steps', {'n': count})}',
                    style: TextStyle(fontFamily: kUiFont, fontSize: 13, color: p.textMuted)),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: p.textMuted),
        ],
      ),
    );
  }
}

// ───────────────────────── خط زمني لقسم ─────────────────────────

class GuideSectionScreen extends StatefulWidget {
  final String section;
  final List<GuideStep> steps;
  const GuideSectionScreen({super.key, required this.section, required this.steps});

  @override
  State<GuideSectionScreen> createState() => _GuideSectionScreenState();
}

class _GuideSectionScreenState extends State<GuideSectionScreen> with WidgetsBindingObserver, UsageTracking<GuideSectionScreen> {
  @override
  String get usageFeature => 'guide';

  final Set<String> _done = {};
  String? _open;

  @override
  void initState() {
    super.initState();
    _open = widget.steps.isEmpty ? null : widget.steps.first.id;
  }

  void _toggleDone(GuideStep s) {
    HapticFeedback.selectionClick();
    setState(() {
      if (!_done.remove(s.id)) {
        _done.add(s.id);
        // ننتقل للخطوة التالية تلقائيًا.
        final i = widget.steps.indexOf(s);
        if (i + 1 < widget.steps.length) _open = widget.steps[i + 1].id;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final total = widget.steps.length;
    final lang = context.appLang.code;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(context.tr('guide.sec.${widget.section}')),
        actions: [
          IconButton(
            key: const Key('guide-reset'),
            tooltip: context.tr('guide.reset'),
            onPressed: _done.isEmpty
                ? null
                : () => setState(() {
                      _done.clear();
                      _open = widget.steps.first.id;
                    }),
            icon: const Icon(Icons.restart_alt_rounded),
          ),
        ],
      ),
      body: AyahBackground(
        child: SafeArea(
          child: ListView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
            children: [
              GlassCard(
                key: const Key('guide-progress'),
                radius: 18,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        _done.length == total ? context.tr('guide.allDone') : context.tr('guide.progress', {'done': _done.length, 'total': total}),
                        style: TextStyle(fontFamily: kUiFont, fontSize: 15, fontWeight: FontWeight.w700, color: p.text)),
                    const SizedBox(height: 8),
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: total == 0 ? 0 : _done.length / total),
                      duration: const Duration(milliseconds: 400),
                      curve: Curves.easeOutCubic,
                      builder: (_, v, __) => ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: v,
                          minHeight: 8,
                          backgroundColor: p.accent.withValues(alpha: 0.15),
                          valueColor: AlwaysStoppedAnimation(p.accent),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              for (var i = 0; i < total; i++)
                _StepRow(
                  step: widget.steps[i],
                  number: i + 1,
                  isLast: i == total - 1,
                  lang: lang,
                  done: _done.contains(widget.steps[i].id),
                  open: _open == widget.steps[i].id,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _open = _open == widget.steps[i].id ? null : widget.steps[i].id);
                  },
                  onToggleDone: () => _toggleDone(widget.steps[i]),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  final GuideStep step;
  final int number;
  final bool isLast;
  final String lang;
  final bool done;
  final bool open;
  final VoidCallback onTap;
  final VoidCallback onToggleDone;
  const _StepRow({
    required this.step,
    required this.number,
    required this.isLast,
    required this.lang,
    required this.done,
    required this.open,
    required this.onTap,
    required this.onToggleDone,
  });

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final tr = step.duaTranslation(lang);
    return Stack(
      children: [
        // خط الربط بين الدوائر (بلا IntrinsicHeight لأن AnimatedSize يربك قياسه أثناء الحركة).
        if (!isLast)
          PositionedDirectional(
            start: 21,
            top: 34,
            bottom: 0,
            width: 2,
            child: Container(color: p.accent.withValues(alpha: 0.3)),
          ),
        Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 44,
            child: Column(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: done ? p.accent : p.accent.withValues(alpha: 0.15),
                    border: Border.all(color: p.accent, width: 1.5),
                  ),
                  child: done
                      ? const Icon(Icons.check_rounded, size: 20, color: Colors.black)
                      : Text(AppStrings.of(context).digits('$number'),
                          style: TextStyle(fontFamily: kUiFont, fontSize: 14, fontWeight: FontWeight.w700, color: p.accentText)),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: GlassCard(
                key: Key('guide-step-${step.id}'),
                radius: 18,
                highlight: open,
                padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                onTap: onTap,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(
                        child: Text(step.title(lang),
                            style: TextStyle(
                                fontFamily: kUiFont,
                                fontSize: 16,
                                height: 1.35,
                                fontWeight: FontWeight.w700,
                                color: done ? p.textMuted : p.text)),
                      ),
                      IconButton(
                        key: Key('guide-check-${step.id}'),
                        tooltip: done ? context.tr('guide.unmark') : context.tr('guide.markDone'),
                        onPressed: onToggleDone,
                        icon: Icon(done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                            color: done ? p.accent : p.textMuted),
                      ),
                    ]),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topCenter,
                      child: open
                          ? Padding(
                              padding: const EdgeInsets.only(top: 4, right: 6),
                              child: Column(
                                key: Key('guide-body-${step.id}'),
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(step.body(lang),
                                      style: TextStyle(fontFamily: kUiFont, fontSize: 14.5, height: 1.6, color: p.text)),
                                  if (step.hasDua) ...[
                                    const SizedBox(height: 10),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(14),
                                        color: p.accent.withValues(alpha: 0.10),
                                        border: Border.all(color: p.accent.withValues(alpha: 0.35)),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(context.tr('guide.supplication'),
                                              style: TextStyle(fontFamily: kUiFont, fontSize: 12, color: p.accentText)),
                                          const SizedBox(height: 4),
                                          Directionality(
                                            textDirection: TextDirection.rtl,
                                            child: Text(step.duaAr!,
                                                key: Key('guide-dua-${step.id}'),
                                                style: TextStyle(
                                                    fontFamily: AyahFont.amiriQuran.family, fontSize: 20, height: 1.9, color: p.text)),
                                          ),
                                          if (tr != null) ...[
                                            const SizedBox(height: 6),
                                            Text(tr, style: TextStyle(fontFamily: kUiFont, fontSize: 13.5, height: 1.55, color: p.textMuted)),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 8),
                                  Text('${context.tr('guide.source')}: ${step.reference(lang)}',
                                      key: Key('guide-ref-${step.id}'),
                                      style: TextStyle(fontFamily: kUiFont, fontSize: 12, color: p.accentText)),
                                ],
                              ),
                            )
                          : const SizedBox(width: double.infinity),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
        ),
      ],
    );
  }
}
