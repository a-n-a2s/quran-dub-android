// المسبحة الإلكترونية (طلب أنس 2026-12-02): عدّاد دائري أو مربع أو مستطيل تحيط به نقاط
// تضيء مع كل ضغطة، بمراحل ودورات بحسب السنة، وعدّ بأزرار الصوت (رفع/خفض)، وإنجازات.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/strings.dart';
import '../overlay/ayah_font.dart';
import '../platform/tasbih_keys.dart';
import '../tasbih/tasbih_model.dart';
import '../tasbih/tasbih_repository.dart';
import '../ui/app_theme.dart';
import '../ui/ayah_widgets.dart';
import '../usage/usage_data.dart';
import '../usage/usage_tracker.dart';

/// مسار حدّ الشكل يبدأ من منتصف الأعلى باتجاه عقارب الساعة (الدائرة: نصف قطر = نصف الضلع).
Path tasbihOutline(Rect rc, double r) {
  final rr = math.min(r, math.min(rc.width, rc.height) / 2);
  return Path()
    ..moveTo(rc.center.dx, rc.top)
    ..lineTo(rc.right - rr, rc.top)
    ..arcToPoint(Offset(rc.right, rc.top + rr), radius: Radius.circular(rr))
    ..lineTo(rc.right, rc.bottom - rr)
    ..arcToPoint(Offset(rc.right - rr, rc.bottom), radius: Radius.circular(rr))
    ..lineTo(rc.left + rr, rc.bottom)
    ..arcToPoint(Offset(rc.left, rc.bottom - rr), radius: Radius.circular(rr))
    ..lineTo(rc.left, rc.top + rr)
    ..arcToPoint(Offset(rc.left + rr, rc.top), radius: Radius.circular(rr))
    ..close();
}

/// مواضع [n] نقطة موزعة بالتساوي على محيط الشكل.
List<Offset> tasbihDotPositions(Rect rc, double r, int n) {
  final metric = tasbihOutline(rc, r).computeMetrics().first;
  return [
    for (var i = 0; i < n; i++) metric.getTangentForOffset(metric.length * (i + 0.5) / n)!.position,
  ];
}

class _PadPainter extends CustomPainter {
  final TasbihShape shape;
  final int dots;
  final int lit;
  final double pulse; // 0→1 بعد الضغط
  final double celebrate; // 0→1 عند إتمام دورة
  final Color accent;
  final Color glow;
  const _PadPainter({
    required this.shape,
    required this.dots,
    required this.lit,
    required this.pulse,
    required this.celebrate,
    required this.accent,
    required this.glow,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final inset = 14.0;
    final rc = Rect.fromLTWH(inset, inset, size.width - inset * 2, size.height - inset * 2);
    final radius = shape == TasbihShape.circle ? rc.shortestSide / 2 : 34.0;
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = accent.withValues(alpha: 0.22);
    canvas.drawPath(tasbihOutline(rc, radius), track);
    final pos = tasbihDotPositions(rc, radius, dots);
    final base = dots <= 33 ? 6.0 : (dots <= 60 ? 4.6 : 3.5);
    for (var i = 0; i < pos.length; i++) {
      final isLit = i < lit || celebrate > 0;
      var r = base;
      if (i == lit - 1 && celebrate == 0) r = base * (1 + 0.9 * (1 - pulse));
      if (celebrate > 0) {
        final wave = math.sin((celebrate * math.pi * 2) - (i / pos.length) * math.pi * 4);
        r = base * (1 + 0.45 * wave.clamp(0.0, 1.0));
      }
      if (isLit) {
        canvas.drawCircle(pos[i], r * 2.1, Paint()..color = glow.withValues(alpha: 0.16));
        canvas.drawCircle(pos[i], r, Paint()..color = accent);
      } else {
        canvas.drawCircle(pos[i], base * 0.8, Paint()..color = accent.withValues(alpha: 0.28));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PadPainter o) =>
      o.shape != shape || o.dots != dots || o.lit != lit || o.pulse != pulse || o.celebrate != celebrate || o.accent != accent;
}

// ───────────────────────── بطاقة الرئيسية ─────────────────────────

class TasbihFeatureCard extends StatefulWidget {
  const TasbihFeatureCard({super.key});

  @override
  State<TasbihFeatureCard> createState() => _TasbihFeatureCardState();
}

class _TasbihFeatureCardState extends State<TasbihFeatureCard> {
  @override
  void initState() {
    super.initState();
    TasbihRepository.instance.load();
  }

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return ValueListenableBuilder<TasbihState>(
      valueListenable: TasbihRepository.instance.state,
      builder: (_, s, __) => GlassCard(
        key: const Key('home-tasbih-card'),
        onTap: () {
          HapticFeedback.selectionClick();
          Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TasbihScreen()));
        },
        child: Row(
          children: [
            SizedBox(
              width: 76,
              height: 76,
              child: CustomPaint(
                painter: _PadPainter(
                  shape: TasbihShape.circle,
                  dots: 24,
                  lit: (s.target <= 0 ? 0 : (s.count * 24 ~/ s.target)).clamp(0, 24),
                  pulse: 1,
                  celebrate: 0,
                  accent: p.accent,
                  glow: p.accentText,
                ),
                child: Center(
                  child: Text(AppStrings.of(context).digits('${s.count}'),
                      style: TextStyle(fontFamily: kUiFont, fontSize: 20, fontWeight: FontWeight.w700, color: p.text)),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.tr('tasbih.title'),
                      style: TextStyle(fontFamily: kUiFont, fontSize: 21, fontWeight: FontWeight.w700, color: p.text)),
                  const SizedBox(height: 4),
                  Text(context.tr('tasbih.cardSub'),
                      style: TextStyle(fontFamily: kUiFont, fontSize: 13, height: 1.4, color: p.textMuted)),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: p.accentText, size: 28),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────── الصفحة ─────────────────────────

class TasbihScreen extends StatefulWidget {
  const TasbihScreen({super.key});

  @override
  State<TasbihScreen> createState() => _TasbihScreenState();
}

class _TasbihScreenState extends State<TasbihScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver, UsageTracking<TasbihScreen> {
  @override
  String get usageFeature => 'tasbih';

  final _repo = TasbihRepository.instance;
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 260), value: 1);
  late final AnimationController _celebrate =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  void initState() {
    super.initState();
    _repo.load().then((_) {
      if (mounted) _syncKeys();
    });
  }

  @override
  void dispose() {
    TasbihKeys.disable();
    _pulse.dispose();
    _celebrate.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) _syncKeys();
  }

  void _syncKeys() {
    if (_repo.state.value.volumeKeys) {
      TasbihKeys.enable(_tap);
    } else {
      TasbihKeys.disable();
    }
  }

  void _tap() {
    if (!mounted) return;
    final outcome = _repo.tap();
    _pulse.forward(from: 0);
    switch (outcome) {
      case TapOutcome.none:
        HapticFeedback.lightImpact();
      case TapOutcome.stageDone:
        HapticFeedback.mediumImpact();
        _say(context.tr('tasbih.stageDone'));
      case TapOutcome.roundDone:
        HapticFeedback.heavyImpact();
        _celebrate.forward(from: 0);
        _say(context.tr('tasbih.roundDone'));
    }
  }

  void _say(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg), duration: const Duration(milliseconds: 1400)));
  }

  Future<void> _confirmReset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(ctx.tr('tasbih.resetConfirm')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.tr('common.cancel'))),
          TextButton(
            key: const Key('tasbih-reset-yes'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(ctx.tr('tasbih.resetYes')),
          ),
        ],
      ),
    );
    if (ok == true) _repo.resetCurrent();
  }

  Future<void> _customTarget() async {
    final c = TextEditingController(text: '${_repo.state.value.customTarget}');
    final n = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.tr('tasbih.customPrompt')),
        content: TextField(
          key: const Key('tasbih-target-field'),
          controller: c,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(ctx.tr('common.cancel'))),
          TextButton(
            key: const Key('tasbih-target-ok'),
            onPressed: () => Navigator.pop(ctx, int.tryParse(c.text)),
            child: Text(ctx.tr('common.save')),
          ),
        ],
      ),
    );
    c.dispose();
    if (n != null && n > 0) _repo.setTarget(n);
  }

  /// [scrolls]: الشريحة داخل صف يتمرّر أفقياً، فتأخذ عرض نصها كاملاً بلا قصّ.
  Widget _chip(String label, bool selected, VoidCallback onTap, {Key? key, bool scrolls = false}) {
    final p = AyahPalette.of(context);
    final style = TextStyle(fontFamily: kUiFont, fontSize: 13.5, color: selected ? Colors.black : p.text);
    return ChoiceChip(
      key: key,
      label: scrolls
          ? Text(label, maxLines: 1, softWrap: false, style: style)
          : ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 280),
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
            ),
      selected: selected,
      selectedColor: p.accent,
      onSelected: (_) {
        HapticFeedback.selectionClick();
        onTap();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final lang = context.appLang;
    final digits = AppStrings.of(context).digits;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(context.tr('tasbih.title')),
        actions: [
          ValueListenableBuilder<TasbihState>(
            valueListenable: _repo.state,
            builder: (_, s, __) => IconButton(
              key: const Key('tasbih-undo'),
              tooltip: context.tr('tasbih.undo'),
              onPressed: (s.count == 0 && s.stage == 0 && s.roundsDone == 0) ? null : _repo.undo,
              icon: const Icon(Icons.undo_rounded),
            ),
          ),
          IconButton(
            key: const Key('tasbih-reset'),
            tooltip: context.tr('tasbih.reset'),
            onPressed: _confirmReset,
            icon: const Icon(Icons.restart_alt_rounded),
          ),
        ],
      ),
      body: AyahBackground(
        child: SafeArea(
          child: ValueListenableBuilder<TasbihState>(
            valueListenable: _repo.state,
            builder: (context, s, _) {
              final preset = s.preset;
              final stage = s.currentStage;
              final padW = math.min(MediaQuery.sizeOf(context).width - 56, 320.0);
              final padH = s.shape == TasbihShape.rect ? padW * 0.62 : padW;
              final today = UsageTracker.instance.data.on(UsageTracker.instance.clock())?.counts['tasbih'] ?? 0;
              final arabic = AppStrings(AppLang.ar).t('tasbih.d.${stage.dhikr}');
              final translation = lang == AppLang.ar || preset.isFree ? null : context.tr('tasbih.d.${stage.dhikr}');
              return ListView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                children: [
                  // صف واحد قابل للتمرير أفقيًا ليبقى العدّاد قريبًا من أعلى الشاشة.
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final pr in kTasbihPresets) ...[
                          _chip(context.tr('tasbih.preset.${pr.id}'), s.presetId == pr.id, () => _repo.selectPreset(pr.id),
                              key: Key('tasbih-preset-${pr.id}'), scrolls: true),
                          const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final sh in TasbihShape.values)
                        _chip(context.tr('tasbih.shape.${sh.name}'), s.shape == sh, () => _repo.setShape(sh),
                            key: Key('tasbih-shape-${sh.name}')),
                    ],
                  ),
                  if (preset.isFree) ...[
                    const SizedBox(height: 12),
                    Text(context.tr('tasbih.target'), style: TextStyle(fontFamily: kUiFont, fontSize: 13, color: p.textMuted)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final t in const [33, 99, 100])
                          _chip(digits('$t'), s.customTarget == t, () => _repo.setTarget(t), key: Key('tasbih-target-$t')),
                        _chip(
                            const [33, 99, 100].contains(s.customTarget) ? context.tr('tasbih.custom') : digits('${s.customTarget}'),
                            !const [33, 99, 100].contains(s.customTarget),
                            _customTarget,
                            key: const Key('tasbih-target-custom')),
                      ],
                    ),
                  ],
                  if (preset.stages.length > 1) ...[
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < preset.stages.length; i++) ...[
                          if (i > 0) const SizedBox(width: 6),
                          AnimatedContainer(
                            key: Key('tasbih-stage-$i'),
                            duration: const Duration(milliseconds: 250),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              color: i == s.stage ? p.accent : (i < s.stage ? p.accent.withValues(alpha: 0.35) : p.accent.withValues(alpha: 0.12)),
                            ),
                            child: Text(digits('${preset.stages[i].target}'),
                                style: TextStyle(
                                    fontFamily: kUiFont,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: i == s.stage ? Colors.black : p.text)),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Center(
                      child: Text(context.tr('tasbih.stage', {'i': s.stage + 1, 'n': preset.stages.length}),
                          key: const Key('tasbih-stage-label'),
                          style: TextStyle(fontFamily: kUiFont, fontSize: 12.5, color: p.textMuted)),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Center(
                    child: GestureDetector(
                      key: const Key('tasbih-pad'),
                      behavior: HitTestBehavior.opaque,
                      onTap: _tap,
                      child: AnimatedSize(
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic,
                        child: AnimatedBuilder(
                          animation: Listenable.merge([_pulse, _celebrate]),
                          builder: (_, __) => SizedBox(
                            width: padW,
                            height: padH,
                            child: CustomPaint(
                              painter: _PadPainter(
                                shape: s.shape,
                                dots: s.dotCount,
                                lit: s.litDots,
                                pulse: _pulse.value,
                                celebrate: _celebrate.isAnimating ? _celebrate.value : 0,
                                accent: p.accent,
                                glow: p.accentText,
                              ),
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Transform.scale(
                                      scale: 1 + 0.08 * (1 - _pulse.value),
                                      child: Text(digits('${s.count}'),
                                          key: const Key('tasbih-count'),
                                          style: TextStyle(
                                              fontFamily: kUiFont, fontSize: 64, fontWeight: FontWeight.w700, color: p.accentText)),
                                    ),
                                    Text('/ ${digits('${s.target}')}',
                                        key: const Key('tasbih-target'),
                                        style: TextStyle(fontFamily: kUiFont, fontSize: 18, color: p.textMuted)),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Center(
                    child: Text(context.tr('tasbih.tapHint'),
                        style: TextStyle(fontFamily: kUiFont, fontSize: 12.5, color: p.textMuted)),
                  ),
                  if (!preset.isFree) ...[
                    const SizedBox(height: 14),
                    GlassCard(
                      key: const Key('tasbih-dhikr'),
                      radius: 18,
                      child: Column(
                        children: [
                          Directionality(
                            textDirection: TextDirection.rtl,
                            child: Text(arabic,
                                textAlign: TextAlign.center,
                                style: TextStyle(fontFamily: AyahFont.amiriQuran.family, fontSize: 26, height: 1.8, color: p.text)),
                          ),
                          if (translation != null) ...[
                            const SizedBox(height: 6),
                            Text(translation,
                                textAlign: TextAlign.center,
                                style: TextStyle(fontFamily: kUiFont, fontSize: 14, height: 1.5, color: p.textMuted)),
                          ],
                          const SizedBox(height: 8),
                          Text('${context.tr('tasbih.source')}: ${lang == AppLang.ar ? preset.refAr : preset.refEn}',
                              style: TextStyle(fontFamily: kUiFont, fontSize: 12, color: p.accentText)),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Row(children: [
                    Expanded(child: _Stat(label: context.tr('tasbih.rounds', {'n': s.roundsDone}), keyName: 'tasbih-rounds')),
                    const SizedBox(width: 8),
                    Expanded(child: _Stat(label: context.tr('tasbih.today', {'n': today}), keyName: 'tasbih-today')),
                    const SizedBox(width: 8),
                    Expanded(child: _Stat(label: context.tr('tasbih.total', {'n': s.total}), keyName: 'tasbih-total')),
                  ]),
                  const SizedBox(height: 14),
                  GlassCard(
                    radius: 18,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    child: SwitchListTile(
                      key: const Key('tasbih-volume'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(context.tr('tasbih.volume'), style: TextStyle(fontFamily: kUiFont, fontSize: 15, color: p.text)),
                      subtitle: Text(context.tr('tasbih.volumeHint'),
                          style: TextStyle(fontFamily: kUiFont, fontSize: 12, color: p.textMuted)),
                      value: s.volumeKeys,
                      onChanged: (v) {
                        _repo.setVolumeKeys(v);
                        _syncKeys();
                      },
                    ),
                  ),
                  const SizedBox(height: 14),
                  SectionTitle(context.tr('tasbih.milestones')),
                  const SizedBox(height: 8),
                  Row(children: [
                    for (final m in const [100, 1000, 10000]) ...[
                      Expanded(child: _Milestone(goal: m, total: s.total)),
                      if (m != 10000) const SizedBox(width: 8),
                    ],
                  ]),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String keyName;
  const _Stat({required this.label, required this.keyName});

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return GlassCard(
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
      child: FitText(label,
          key: Key(keyName),
          alignment: Alignment.center,
          style: TextStyle(fontFamily: kUiFont, fontSize: 14, fontWeight: FontWeight.w700, color: p.text)),
    );
  }
}

class _Milestone extends StatelessWidget {
  final int goal;
  final int total;
  const _Milestone({required this.goal, required this.total});

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final done = total >= goal;
    return GlassCard(
      key: Key('tasbih-ms-$goal'),
      radius: 16,
      highlight: done,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      child: Column(children: [
        Icon(done ? Icons.emoji_events_rounded : Icons.lock_outline_rounded, color: done ? p.accent : p.textMuted),
        const SizedBox(height: 4),
        FitText(AppStrings.of(context).digits('$goal'),
            alignment: Alignment.center,
            style: TextStyle(fontFamily: kUiFont, fontSize: 15, fontWeight: FontWeight.w700, color: done ? p.accentText : p.textMuted)),
      ]),
    );
  }
}
