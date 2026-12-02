// الإحصائيات (طلب أنس 2026-12-02): بطاقة بالرئيسية تلخّص اليوم، وصفحة تفصيلية
// (يوم/أسبوع/شهر/سنة) برسم أعمدة تفاعلي وجدول وقت لكل خاصية وإنجازات.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../khatma/khatma_repository.dart';
import '../l10n/strings.dart';
import '../ui/app_theme.dart';
import '../ui/ayah_widgets.dart';
import '../usage/usage_data.dart';
import '../usage/usage_tracker.dart';

enum StatsPeriod { day, week, month, year }

DateTime _d(DateTime x) => DateTime(x.year, x.month, x.day);

/// حدود الفترة التي تحتوي [anchor]. الأسبوع يبدأ بالسبت.
({DateTime from, DateTime to}) statsRange(StatsPeriod p, DateTime anchor) {
  final a = _d(anchor);
  switch (p) {
    case StatsPeriod.day:
      return (from: a, to: a);
    case StatsPeriod.week:
      final from = DateTime(a.year, a.month, a.day - ((a.weekday + 1) % 7));
      return (from: from, to: DateTime(from.year, from.month, from.day + 6));
    case StatsPeriod.month:
      return (from: DateTime(a.year, a.month, 1), to: DateTime(a.year, a.month + 1, 0));
    case StatsPeriod.year:
      return (from: DateTime(a.year, 1, 1), to: DateTime(a.year, 12, 31));
  }
}

/// يحرّك المرساة بفترة واحدة (±1).
DateTime shiftAnchor(StatsPeriod p, DateTime a, int dir) => switch (p) {
      StatsPeriod.day => DateTime(a.year, a.month, a.day + dir),
      StatsPeriod.week => DateTime(a.year, a.month, a.day + 7 * dir),
      StatsPeriod.month => DateTime(a.year, a.month + dir, 1),
      StatsPeriod.year => DateTime(a.year + dir, 1, 1),
    };

String fmtDuration(BuildContext c, int secs) {
  if (secs < 60) return c.tr('stats.fmtS', {'n': secs});
  final m = secs ~/ 60;
  if (m < 60) return c.tr('stats.fmtM', {'n': m});
  return c.tr('stats.fmtHM', {'h': m ~/ 60, 'm': m % 60});
}

IconData usageIcon(String f) => switch (f) {
      'mushaf' => Icons.menu_book_rounded,
      'adhkar' => Icons.wb_twilight_rounded,
      'duas' => Icons.volunteer_activism_rounded,
      'khatma' => Icons.auto_stories_rounded,
      'names' => Icons.auto_awesome_rounded,
      'guide' => Icons.mosque_rounded,
      'tasbih' => Icons.radio_button_checked_rounded,
      'editor' => Icons.movie_creation_rounded,
      _ => Icons.circle,
    };

String _dateStr(BuildContext c, DateTime d) {
  String two(int v) => v.toString().padLeft(2, '0');
  return AppStrings.of(c).digits('${d.year}-${two(d.month)}-${two(d.day)}');
}

// ───────────────────────── بطاقة الرئيسية ─────────────────────────

class StatsFeatureCard extends StatefulWidget {
  const StatsFeatureCard({super.key});

  @override
  State<StatsFeatureCard> createState() => _StatsFeatureCardState();
}

class _StatsFeatureCardState extends State<StatsFeatureCard> {
  @override
  void initState() {
    super.initState();
    UsageTracker.instance.load();
  }

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return ValueListenableBuilder<int>(
      valueListenable: UsageTracker.instance.changes,
      builder: (_, __, ___) {
        final u = UsageTracker.instance.data;
        final now = UsageTracker.instance.clock();
        final today = _d(now);
        final week = statsRange(StatsPeriod.week, today);
        final vals = [
          for (var i = 0; i < 7; i++)
            u.seconds(DateTime(week.from.year, week.from.month, week.from.day + i),
                    DateTime(week.from.year, week.from.month, week.from.day + i)) /
                60.0,
        ];
        return GlassCard(
          key: const Key('home-stats-card'),
          onTap: () {
            HapticFeedback.selectionClick();
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StatsScreen()));
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Icon(Icons.insights_rounded, color: p.accentText, size: 28),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(context.tr('stats.title'),
                        style: TextStyle(fontFamily: kUiFont, fontSize: 21, fontWeight: FontWeight.w700, color: p.text)),
                    Text(context.tr('stats.cardSub'),
                        style: TextStyle(fontFamily: kUiFont, fontSize: 12.5, color: p.textMuted)),
                  ]),
                ),
                Icon(Icons.chevron_right_rounded, color: p.textMuted),
              ]),
              const SizedBox(height: 14),
              Row(children: [
                _Mini(label: context.tr('stats.timeToday'), value: fmtDuration(context, u.seconds(today, today))),
                _Mini(label: context.tr('stats.pagesToday'), value: AppStrings.of(context).digits('${u.pages(today, today)}')),
                _Mini(label: context.tr('stats.streak'), value: AppStrings.of(context).digits('${u.streak(today)}')),
              ]),
              const SizedBox(height: 12),
              _BarChart(
                key: const Key('home-stats-chart'),
                animationKey: 'home${vals.join(',')}',
                values: vals,
                labels: [for (var i = 0; i < 7; i++) ''],
                selected: (today.difference(week.from).inDays).clamp(0, 6),
                height: 56,
                showTip: false,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Mini extends StatelessWidget {
  final String label;
  final String value;
  const _Mini({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return Expanded(
      child: Column(children: [
        FitText(value,
            alignment: Alignment.center,
            style: TextStyle(fontFamily: kUiFont, fontSize: 20, fontWeight: FontWeight.w700, color: p.accentText)),
        FitText(label,
            alignment: Alignment.center, style: TextStyle(fontFamily: kUiFont, fontSize: 12, color: p.textMuted)),
      ]),
    );
  }
}

// ───────────────────────── رسم الأعمدة ─────────────────────────

class _BarChart extends StatelessWidget {
  final String animationKey;
  final List<double> values;
  final List<String> labels;
  final int? selected;
  final ValueChanged<int>? onSelect;
  final double height;
  final bool showTip;
  const _BarChart({
    super.key,
    required this.animationKey,
    required this.values,
    required this.labels,
    this.selected,
    this.onSelect,
    this.height = 140,
    this.showTip = true,
  });

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final maxV = values.fold<double>(0, (a, b) => a > b ? a : b);
    return TweenAnimationBuilder<double>(
      key: ValueKey(animationKey),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      builder: (_, t, __) => SizedBox(
        height: height + (labels.any((l) => l.isNotEmpty) ? 22 : 0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < values.length; i++)
              Expanded(
                child: GestureDetector(
                  key: Key('stats-bar-$i'),
                  behavior: HitTestBehavior.opaque,
                  onTap: onSelect == null ? null : () => onSelect!(i),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: values.length > 20 ? 1 : 3),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Container(
                          height: maxV <= 0 ? 3 : (3 + (height - 3) * (values[i] / maxV) * t),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(6),
                            color: i == selected ? p.accent : p.accent.withValues(alpha: values[i] > 0 ? 0.45 : 0.15),
                          ),
                        ),
                        if (labels.any((l) => l.isNotEmpty))
                          SizedBox(
                            height: 22,
                            child: Center(
                              child: FitText(labels[i],
                                  alignment: Alignment.center,
                                  style: TextStyle(
                                      fontFamily: kUiFont,
                                      fontSize: 10.5,
                                      color: i == selected ? p.accentText : p.textMuted)),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────── الصفحة التفصيلية ─────────────────────────

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  StatsPeriod _period = StatsPeriod.week;
  late DateTime _anchor = _d(UsageTracker.instance.clock());
  String? _feature;
  int? _picked;

  @override
  void initState() {
    super.initState();
    UsageTracker.instance.load();
    KhatmaRepository.instance.load();
  }

  bool get _atPresent {
    final r = statsRange(_period, _anchor);
    final today = _d(UsageTracker.instance.clock());
    return !r.to.isBefore(today);
  }

  void _move(int dir) {
    HapticFeedback.selectionClick();
    setState(() {
      _anchor = shiftAnchor(_period, _anchor, dir);
      _picked = null;
    });
  }

  String _rangeLabel(BuildContext c) {
    final r = statsRange(_period, _anchor);
    switch (_period) {
      case StatsPeriod.day:
        return _dateStr(c, r.from);
      case StatsPeriod.week:
        return '${_dateStr(c, r.from)}  →  ${_dateStr(c, r.to)}';
      case StatsPeriod.month:
        return '${c.tr('stats.m.${r.from.month}')} ${AppStrings.of(c).digits('${r.from.year}')}';
      case StatsPeriod.year:
        return AppStrings.of(c).digits('${r.from.year}');
    }
  }

  /// أعمدة الرسم: (قيمة بالدقائق، وسم، وصف التلميح).
  List<({double v, String label, String tip})> _buckets(BuildContext c, UsageData u) {
    final r = statsRange(_period, _anchor);
    double mins(DateTime a, DateTime b) => u.seconds(a, b, _feature) / 60.0;
    final out = <({double v, String label, String tip})>[];
    String tip(String when, int secs) => '$when · ${fmtDuration(c, secs)}';
    if (_period == StatsPeriod.year) {
      for (var m = 1; m <= 12; m++) {
        final a = DateTime(r.from.year, m, 1), b = DateTime(r.from.year, m + 1, 0);
        out.add((v: mins(a, b), label: c.tr('stats.m.$m'), tip: tip(c.tr('stats.m.$m'), u.seconds(a, b, _feature))));
      }
      return out;
    }
    // اليوم: الأيام السبعة المنتهية بهذا اليوم للسياق؛ الباقي: كل أيام الفترة.
    final from = _period == StatsPeriod.day ? DateTime(r.from.year, r.from.month, r.from.day - 6) : r.from;
    final to = r.to;
    for (var d = from; !d.isAfter(to); d = DateTime(d.year, d.month, d.day + 1)) {
      final secs = u.seconds(d, d, _feature);
      out.add((
        v: secs / 60.0,
        label: _period == StatsPeriod.month
            ? (d.day % 5 == 0 || d.day == 1 ? AppStrings.of(c).digits('${d.day}') : '')
            : c.tr('stats.wd.${d.weekday}'),
        tip: tip(_dateStr(c, d), secs),
      ));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return Builder(
      builder: (_) => Scaffold(
        extendBodyBehindAppBar: true,
        appBar: AppBar(title: Text(context.tr('stats.title'))),
        body: AyahBackground(
          child: SafeArea(
            child: ValueListenableBuilder<int>(
              valueListenable: UsageTracker.instance.changes,
              builder: (context, _, __) {
                final u = UsageTracker.instance.data;
                final r = statsRange(_period, _anchor);
                final totals = u.featureTotals(r.from, r.to);
                final total = totals.values.fold(0, (a, b) => a + b);
                final bars = _buckets(context, u);
                final sel = (_picked ?? (_period == StatsPeriod.day ? bars.length - 1 : null));
                final keys = [for (final f in kUsageFeatures) if ((totals[f] ?? 0) > 0) f]
                  ..sort((a, b) => totals[b]!.compareTo(totals[a]!));
                return ListView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                  children: [
                    SegmentedButton<StatsPeriod>(
                      key: const Key('stats-period'),
                      showSelectedIcon: false,
                      segments: [
                        for (final s in StatsPeriod.values)
                          ButtonSegment(
                            value: s,
                            label: FitText(context.tr('stats.${s.name}'), alignment: Alignment.center),
                          ),
                      ],
                      selected: {_period},
                      onSelectionChanged: (v) {
                        HapticFeedback.selectionClick();
                        setState(() {
                          _period = v.first;
                          _anchor = _d(UsageTracker.instance.clock());
                          _picked = null;
                        });
                      },
                    ),
                    const SizedBox(height: 10),
                    Row(children: [
                      IconButton(
                        key: const Key('stats-prev'),
                        tooltip: context.tr('stats.prev'),
                        onPressed: () => _move(-1),
                        icon: const Icon(Icons.chevron_left_rounded),
                      ),
                      Expanded(
                        child: FitText(_rangeLabel(context),
                            key: const Key('stats-range'),
                            alignment: Alignment.center,
                            style: TextStyle(fontFamily: kUiFont, fontSize: 17, fontWeight: FontWeight.w700, color: p.text)),
                      ),
                      IconButton(
                        key: const Key('stats-next'),
                        tooltip: context.tr('stats.next'),
                        onPressed: _atPresent ? null : () => _move(1),
                        icon: const Icon(Icons.chevron_right_rounded),
                      ),
                    ]),
                    const SizedBox(height: 6),
                    Row(children: [
                      Expanded(child: _Tile(label: context.tr('stats.total'), value: fmtDuration(context, total), icon: Icons.timer_rounded)),
                      const SizedBox(width: 8),
                      Expanded(
                          child: _Tile(
                              label: context.tr('stats.pages'),
                              value: AppStrings.of(context).digits('${u.pages(r.from, r.to)}'),
                              icon: Icons.menu_book_rounded)),
                      const SizedBox(width: 8),
                      Expanded(
                          child: _Tile(
                              label: context.tr('stats.activeDays'),
                              value: AppStrings.of(context).digits('${u.activeDays(r.from, r.to)}'),
                              icon: Icons.event_available_rounded)),
                    ]),
                    const SizedBox(height: 14),
                    GlassCard(
                      key: const Key('stats-chart-card'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(context.tr('stats.chart'),
                              style: TextStyle(fontFamily: kUiFont, fontSize: 14, color: p.textMuted)),
                          const SizedBox(height: 4),
                          SizedBox(
                            height: 22,
                            child: sel != null && sel < bars.length
                                ? FitText(bars[sel].tip,
                                    key: const Key('stats-tip'),
                                    style: TextStyle(
                                        fontFamily: kUiFont, fontSize: 15, fontWeight: FontWeight.w700, color: p.accentText))
                                : null,
                          ),
                          const SizedBox(height: 8),
                          _BarChart(
                            key: const Key('stats-chart'),
                            animationKey: '${_period.name}${_anchor.toIso8601String()}$_feature',
                            values: [for (final b in bars) b.v],
                            labels: [for (final b in bars) b.label],
                            selected: sel,
                            onSelect: (i) {
                              HapticFeedback.selectionClick();
                              setState(() => _picked = i);
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    SectionTitle(context.tr('stats.byFeature')),
                    const SizedBox(height: 4),
                    Text(context.tr('stats.tapHint'),
                        style: TextStyle(fontFamily: kUiFont, fontSize: 12.5, color: p.textMuted)),
                    const SizedBox(height: 10),
                    if (keys.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Text(context.tr('stats.noData'),
                            key: const Key('stats-empty'),
                            style: TextStyle(fontFamily: kUiFont, fontSize: 14, color: p.textMuted)),
                      )
                    else
                      for (final f in keys) ...[
                        _FeatureRow(
                          feature: f,
                          secs: totals[f]!,
                          total: total,
                          selected: _feature == f,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              _feature = _feature == f ? null : f;
                              _picked = null;
                            });
                          },
                        ),
                        const SizedBox(height: 8),
                      ],
                    const SizedBox(height: 14),
                    SectionTitle(context.tr('stats.achievements')),
                    const SizedBox(height: 10),
                    ..._achievements(context, u),
                    const SizedBox(height: 10),
                    Text(context.tr('stats.localNote'),
                        style: TextStyle(fontFamily: kUiFont, fontSize: 12, color: p.textMuted)),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _achievements(BuildContext context, UsageData u) {
    final khatmas = KhatmaRepository.instance.list.value.completed.length;
    final list = <({String id, int have, int goal})>[
      (id: 'pages100', have: u.allPages, goal: 100),
      (id: 'pages604', have: u.allPages, goal: 604),
      (id: 'streak7', have: u.bestStreak, goal: 7),
      (id: 'streak30', have: u.bestStreak, goal: 30),
      (id: 'hour', have: u.allSeconds ~/ 60, goal: 60),
      (id: 'khatma', have: khatmas, goal: 1),
      (id: 'tasbih1000', have: u.allCount('tasbih'), goal: 1000),
    ];
    return [
      for (final a in list) ...[
        _Achievement(id: a.id, have: a.have, goal: a.goal),
        const SizedBox(height: 8),
      ],
    ];
  }
}

class _Tile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  const _Tile({required this.label, required this.value, required this.icon});

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return GlassCard(
      radius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      child: Column(children: [
        Icon(icon, size: 20, color: p.accentText),
        const SizedBox(height: 4),
        FitText(value,
            alignment: Alignment.center,
            style: TextStyle(fontFamily: kUiFont, fontSize: 19, fontWeight: FontWeight.w700, color: p.text)),
        FitText(label,
            alignment: Alignment.center, style: TextStyle(fontFamily: kUiFont, fontSize: 11.5, color: p.textMuted)),
      ]),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  final String feature;
  final int secs;
  final int total;
  final bool selected;
  final VoidCallback onTap;
  const _FeatureRow(
      {required this.feature, required this.secs, required this.total, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final frac = total <= 0 ? 0.0 : secs / total;
    return GlassCard(
      key: Key('stats-row-$feature'),
      radius: 16,
      highlight: selected,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      onTap: onTap,
      child: Column(children: [
        Row(children: [
          Icon(usageIcon(feature), size: 20, color: p.accentText),
          const SizedBox(width: 10),
          Expanded(
            child: FitText(context.tr('stats.f.$feature'),
                style: TextStyle(fontFamily: kUiFont, fontSize: 15, fontWeight: FontWeight.w700, color: p.text)),
          ),
          Text(fmtDuration(context, secs), style: TextStyle(fontFamily: kUiFont, fontSize: 14, color: p.accentText)),
          const SizedBox(width: 8),
          SizedBox(
            width: 44,
            child: FitText(context.tr('common.percent', {'p': (frac * 100).round()}),
                alignment: AlignmentDirectional.centerEnd,
                style: TextStyle(fontFamily: kUiFont, fontSize: 13, color: p.textMuted)),
          ),
        ]),
        const SizedBox(height: 8),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: frac),
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeOutCubic,
          builder: (_, v, __) => ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: v,
              minHeight: 7,
              backgroundColor: p.accent.withValues(alpha: 0.15),
              valueColor: AlwaysStoppedAnimation(p.accent),
            ),
          ),
        ),
      ]),
    );
  }
}

class _Achievement extends StatelessWidget {
  final String id;
  final int have;
  final int goal;
  const _Achievement({required this.id, required this.have, required this.goal});

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final done = have >= goal;
    final s = AppStrings.of(context);
    return GlassCard(
      key: Key('stats-ach-$id'),
      radius: 16,
      highlight: done,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(children: [
        Icon(done ? Icons.emoji_events_rounded : Icons.lock_outline_rounded, color: done ? p.accent : p.textMuted),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.tr('stats.ach.$id'),
                style: TextStyle(fontFamily: kUiFont, fontSize: 14.5, fontWeight: FontWeight.w700, color: p.text)),
            const SizedBox(height: 6),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: (have / goal).clamp(0.0, 1.0)),
              duration: const Duration(milliseconds: 500),
              builder: (_, v, __) => ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: LinearProgressIndicator(
                  value: v,
                  minHeight: 6,
                  backgroundColor: p.accent.withValues(alpha: 0.15),
                  valueColor: AlwaysStoppedAnimation(p.accent),
                ),
              ),
            ),
          ]),
        ),
        const SizedBox(width: 10),
        Text(done ? context.tr('stats.achDone') : s.digits('${have.clamp(0, goal)} / $goal'),
            style: TextStyle(fontFamily: kUiFont, fontSize: 13, color: done ? p.accentText : p.textMuted)),
      ]),
    );
  }
}
