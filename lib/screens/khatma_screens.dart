// الختمة (طلب أنس 2026-12-02): بطاقة «ختمتي» بتبويب مصحفي، وصفحة الختمات (الجارية
// والمكتملة)، ونموذج ختمة جديدة (اسم، مدة، تواريخ، تقسيم الورد، تذكير)، وصفحة تفاصيل
// بجدول الأيام وتعديل نهاية كل ورد. كل النصوص من جدول اللغات.
import '../usage/usage_tracker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../khatma/khatma.dart';
import '../khatma/khatma_plan.dart';
import '../khatma/khatma_repository.dart';
import '../l10n/strings.dart';
import '../mushaf/mushaf_data.dart';
import '../mushaf/mushaf_repository.dart';
import '../platform/video_exporter.dart';
import '../ui/app_theme.dart';
import '../ui/ayah_widgets.dart';
import 'mushaf/mushaf_reader_screen.dart';

String _num(BuildContext c, int n) => AppStrings.of(c).digits('$n');

String _date(BuildContext c, DateTime d) {
  String two(int v) => v.toString().padLeft(2, '0');
  return AppStrings.of(c).digits('${d.year}-${two(d.month)}-${two(d.day)}');
}

String _time(BuildContext c, int minutes) {
  String two(int v) => v.toString().padLeft(2, '0');
  return AppStrings.of(c).digits('${two(minutes ~/ 60)}:${two(minutes % 60)}');
}

String _daysLabel(BuildContext c, int n) => n == 1 ? c.tr('khatma.days1') : c.tr('khatma.days', {'n': n});

String _splitName(BuildContext c, KhatmaSplit s) => c.tr('khatma.split.${s.name}');

Future<void> _openReader(BuildContext context, int page) async {
  final idx = await MushafRepository.instance.index();
  if (!context.mounted) return;
  await Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => MushafReaderScreen(index: idx, initialPage: page),
  ));
}

/// حلقة تقدّم متحركة (تنتهي عند القيمة، بلا حركة لا نهائية).
class _Ring extends StatelessWidget {
  final double value;
  final double size;
  final Widget? child;
  const _Ring({required this.value, this.size = 72, this.child});

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.clamp(0.0, 1.0)),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: size,
              height: size,
              child: CircularProgressIndicator(
                value: v,
                strokeWidth: 7,
                strokeCap: StrokeCap.round,
                backgroundColor: p.accent.withValues(alpha: 0.18),
                valueColor: AlwaysStoppedAnimation(p.accent),
              ),
            ),
            if (child != null) child!,
          ],
        ),
      ),
    );
  }
}

/// وصف حالة الختمة بالنسبة لليوم.
String _status(BuildContext c, Khatma k, DateTime now) {
  if (k.finished) return c.tr('khatma.finished');
  if (!k.hasStarted(now)) return c.tr('khatma.upcoming', {'date': _date(c, k.start)});
  final missed = k.missedDays(now);
  if (missed > 0) return c.tr('khatma.missed', {'n': missed});
  final day = k.currentDay(now);
  if (k.doneDays.contains(day)) return c.tr('khatma.ahead');
  return c.tr('khatma.onTrack');
}

// ───────────────────────── بطاقة تبويب مصحفي ─────────────────────────

class KhatmaEntryCard extends StatefulWidget {
  const KhatmaEntryCard({super.key});

  @override
  State<KhatmaEntryCard> createState() => _KhatmaEntryCardState();
}

class _KhatmaEntryCardState extends State<KhatmaEntryCard> {
  @override
  void initState() {
    super.initState();
    KhatmaRepository.instance.load();
  }

  void _open() {
    HapticFeedback.selectionClick();
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KhatmaHomeScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return ValueListenableBuilder<KhatmaList>(
      valueListenable: KhatmaRepository.instance.list,
      builder: (_, list, __) {
        final now = DateTime.now();
        final k = list.active.isEmpty ? null : list.active.first;
        final sub = k == null
            ? context.tr('khatma.entryNone')
            : context.tr('khatma.entryActive', {
                'd': k.currentDay(now),
                't': k.days,
                'p': (k.progress * 100).round(),
              });
        return GlassCard(
          key: const Key('khatma-entry-card'),
          onTap: _open,
          highlight: k != null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _Ring(
                    value: k?.progress ?? 0,
                    size: 56,
                    child: Icon(Icons.auto_stories_rounded, color: p.accentText, size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(k?.name ?? context.tr('khatma.title'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontFamily: kUiFont, fontSize: 20, fontWeight: FontWeight.w700, color: p.text)),
                        const SizedBox(height: 2),
                        Text(sub,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontFamily: kUiFont, fontSize: 13, color: p.textMuted)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              GoldButton(
                key: const Key('khatma-start-btn'),
                label: context.tr('khatma.start'),
                icon: Icons.play_arrow_rounded,
                height: 48,
                fontSize: 16,
                onPressed: _open,
              ),
            ],
          ),
        );
      },
    );
  }
}

// ───────────────────────── صفحة الختمات ─────────────────────────

class KhatmaHomeScreen extends StatefulWidget {
  const KhatmaHomeScreen({super.key});

  @override
  State<KhatmaHomeScreen> createState() => _KhatmaHomeScreenState();
}

class _KhatmaHomeScreenState extends State<KhatmaHomeScreen> with WidgetsBindingObserver, UsageTracking<KhatmaHomeScreen> {
  @override
  String get usageFeature => 'khatma';

  late final Future<void> _loaded = KhatmaRepository.instance.load();

  Future<void> _add() async {
    HapticFeedback.selectionClick();
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NewKhatmaScreen()));
  }

  void _detail(Khatma k) {
    HapticFeedback.selectionClick();
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => KhatmaDetailScreen(id: k.id)));
  }

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: Text(context.tr('khatma.title'))),
      body: AyahBackground(
        child: SafeArea(
          child: FutureBuilder<void>(
            future: _loaded,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Center(child: GoldLoader());
              }
              return ValueListenableBuilder<KhatmaList>(
                valueListenable: KhatmaRepository.instance.list,
                builder: (context, list, _) {
                  final now = DateTime.now();
                  final active = list.active;
                  final done = list.completed;
                  return ListView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                    children: [
                      if (active.isEmpty)
                        GlassCard(
                          key: const Key('khatma-empty'),
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            children: [
                              Icon(Icons.auto_stories_rounded, size: 56, color: p.accentText),
                              const SizedBox(height: 12),
                              Text(context.tr('khatma.none'),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      fontFamily: kUiFont, fontSize: 20, fontWeight: FontWeight.w700, color: p.text)),
                              const SizedBox(height: 6),
                              Text(context.tr('khatma.noneHint'),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontFamily: kUiFont, fontSize: 14, color: p.textMuted)),
                              const SizedBox(height: 18),
                              GoldButton(
                                key: const Key('khatma-add'),
                                label: context.tr('khatma.add'),
                                icon: Icons.add_rounded,
                                onPressed: _add,
                              ),
                            ],
                          ),
                        )
                      else ...[
                        SectionTitle(context.tr('khatma.active')),
                        const SizedBox(height: 10),
                        for (final k in active) ...[
                          _KhatmaTile(khatma: k, now: now, onTap: () => _detail(k)),
                          const SizedBox(height: 10),
                        ],
                        const SizedBox(height: 6),
                        GoldOutlineButton(
                          key: const Key('khatma-add'),
                          label: context.tr('khatma.add'),
                          icon: Icons.add_rounded,
                          onPressed: _add,
                        ),
                      ],
                      const SizedBox(height: 24),
                      SectionTitle(context.tr('khatma.completed')),
                      const SizedBox(height: 10),
                      if (done.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(context.tr('khatma.noCompleted'),
                              key: const Key('khatma-no-completed'),
                              style: TextStyle(fontFamily: kUiFont, fontSize: 14, color: p.textMuted)),
                        )
                      else
                        for (final k in done) ...[
                          _KhatmaTile(khatma: k, now: now, onTap: () => _detail(k)),
                          const SizedBox(height: 10),
                        ],
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

class _KhatmaTile extends StatelessWidget {
  final Khatma khatma;
  final DateTime now;
  final VoidCallback onTap;
  const _KhatmaTile({required this.khatma, required this.now, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final k = khatma;
    return GlassCard(
      key: Key('khatma-card-${k.id}'),
      onTap: onTap,
      child: Row(
        children: [
          _Ring(
            value: k.progress,
            size: 60,
            child: k.finished
                ? Icon(Icons.check_rounded, color: p.accentText, size: 28)
                : Text(_num(context, (k.progress * 100).round()),
                    style: TextStyle(fontFamily: kUiFont, fontSize: 15, fontWeight: FontWeight.w700, color: p.text)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(k.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: kUiFont, fontSize: 18, fontWeight: FontWeight.w700, color: p.text)),
                const SizedBox(height: 2),
                Text(context.tr('khatma.startedOn', {'date': _date(context, k.start)}),
                    style: TextStyle(fontFamily: kUiFont, fontSize: 12.5, color: p.textMuted)),
                if (k.finished)
                  Text(context.tr('khatma.finishedOn', {'date': _date(context, k.finishedAt!)}),
                      style: TextStyle(fontFamily: kUiFont, fontSize: 12.5, color: p.accentText))
                else
                  Text(_status(context, k, now),
                      style: TextStyle(fontFamily: kUiFont, fontSize: 12.5, color: p.accentText)),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: p.textMuted),
        ],
      ),
    );
  }
}

// ───────────────────────── ختمة جديدة ─────────────────────────

class NewKhatmaScreen extends StatefulWidget {
  const NewKhatmaScreen({super.key});

  @override
  State<NewKhatmaScreen> createState() => _NewKhatmaScreenState();
}

class _NewKhatmaScreenState extends State<NewKhatmaScreen> with WidgetsBindingObserver, UsageTracking<NewKhatmaScreen> {
  @override
  String get usageFeature => 'khatma';

  static const _presets = [7, 10, 15, 30, 40, 60, 90];

  late final TextEditingController _name;
  bool _nameInit = false;
  DateTime _start = dateOnly(DateTime.now());
  int _days = 30;
  KhatmaSplit _split = KhatmaSplit.pages;
  bool _remind = false;
  int _minutes = 6 * 60;
  bool _saving = false;
  MushafIndex? _index;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController();
    MushafRepository.instance.index().then((i) {
      if (mounted) setState(() => _index = i);
    }).catchError((_) {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_nameInit) {
      _nameInit = true;
      _name.text = context.tr('khatma.defaultName', {'n': KhatmaRepository.instance.list.value.items.length + 1});
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  DateTime get _end => addDays(_start, _days - 1);

  KhatmaPlan get _plan {
    final idx = _index;
    if (idx == null || _split == KhatmaSplit.pages || _split == KhatmaSplit.free) {
      return KhatmaPlan.even(_days);
    }
    if (_split == KhatmaSplit.surahs) {
      return KhatmaPlan.snapped(_days, [for (final s in idx.surahs) s.endPage]);
    }
    final b = <int>[];
    for (var i = 2; i <= idx.pageCount; i++) {
      if (idx.page(i).juz != idx.page(i - 1).juz) b.add(i - 1);
    }
    return KhatmaPlan.snapped(_days, b);
  }

  Future<void> _pickStart() async {
    final today = dateOnly(DateTime.now());
    final d = await showDatePicker(
      context: context,
      initialDate: _start.isBefore(today) ? today : _start,
      firstDate: today,
      lastDate: addDays(today, 365 * 3),
    );
    if (d != null && mounted) setState(() => _start = dateOnly(d));
  }

  Future<void> _pickEnd() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _end,
      firstDate: _start,
      lastDate: addDays(_start, KhatmaPlan.maxDays - 1),
    );
    if (d != null && mounted) setState(() => _days = (daysBetween(_start, dateOnly(d)) + 1).clamp(1, KhatmaPlan.maxDays));
  }

  Future<void> _customDays() async {
    final c = TextEditingController(text: '$_days');
    final n = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.tr('khatma.daysPrompt')),
        content: TextField(
          key: const Key('khatma-days-field'),
          controller: c,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(ctx.tr('common.cancel'))),
          TextButton(
            key: const Key('khatma-days-ok'),
            onPressed: () => Navigator.pop(ctx, int.tryParse(c.text)),
            child: Text(ctx.tr('common.save')),
          ),
        ],
      ),
    );
    c.dispose();
    if (n != null && mounted) setState(() => _days = n.clamp(1, KhatmaPlan.maxDays));
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _minutes ~/ 60, minute: _minutes % 60),
    );
    if (t != null && mounted) setState(() => _minutes = t.hour * 60 + t.minute);
  }

  Future<void> _toggleRemind(bool v) async {
    setState(() => _remind = v);
    if (!v) return;
    final ok = await VideoExporter.requestNotificationPermission();
    if (!ok && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(context.tr('khatma.reminderDenied'))));
    }
  }

  Future<void> _create() async {
    if (_saving) return;
    setState(() => _saving = true);
    final name = _name.text.trim().isEmpty
        ? context.tr('khatma.defaultName', {'n': KhatmaRepository.instance.list.value.items.length + 1})
        : _name.text.trim();
    final messenger = ScaffoldMessenger.of(context);
    final created = context.tr('khatma.created');
    final failed = context.tr('khatma.error');
    final nav = Navigator.of(context);
    try {
      await KhatmaRepository.instance.create(
        name: name,
        start: _start,
        plan: _plan,
        split: _split,
        reminderMinutes: _remind ? _minutes : null,
      );
      HapticFeedback.mediumImpact();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(created)));
      nav.pop();
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(failed)));
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _label(String t) {
    final p = AyahPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
      child: Text(t,
          style: TextStyle(fontFamily: kUiFont, fontSize: 16, fontWeight: FontWeight.w700, color: p.accentText)),
    );
  }

  Widget _chip({Key? key, required String label, required bool selected, required VoidCallback onTap}) {
    final p = AyahPalette.of(context);
    return ChoiceChip(
      key: key,
      label: Text(label, style: TextStyle(fontFamily: kUiFont, fontSize: 14, color: selected ? Colors.black : p.text)),
      selected: selected,
      selectedColor: p.accent,
      onSelected: (_) {
        HapticFeedback.selectionClick();
        onTap();
      },
    );
  }

  Widget _dateTile(Key key, String label, String value, VoidCallback onTap) {
    final p = AyahPalette.of(context);
    return GlassCard(
      key: key,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      radius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontFamily: kUiFont, fontSize: 12, color: p.textMuted)),
          const SizedBox(height: 2),
          Row(children: [
            Icon(Icons.event_rounded, size: 18, color: p.accentText),
            const SizedBox(width: 6),
            Expanded(
              child: FitText(value,
                  style: TextStyle(fontFamily: kUiFont, fontSize: 16, fontWeight: FontWeight.w700, color: p.text)),
            ),
          ]),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final plan = _plan;
    final avg = (kMushafPages / _days).ceil();
    final isPreset = _presets.contains(_days);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: Text(context.tr('khatma.newTitle'))),
      body: AyahBackground(
        child: SafeArea(
          child: ListView(
            physics: const BouncingScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
            children: [
              _label(context.tr('khatma.name')),
              TextField(
                key: const Key('khatma-name'),
                controller: _name,
                maxLength: 40,
                style: TextStyle(fontFamily: kUiFont, fontSize: 16, color: p.text),
                decoration: const InputDecoration(counterText: ''),
              ),
              _label(context.tr('khatma.duration')),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final n in _presets)
                    _chip(
                      key: Key('khatma-days-$n'),
                      label: _days1(n),
                      selected: _days == n,
                      onTap: () => setState(() => _days = n),
                    ),
                  _chip(
                    key: const Key('khatma-days-custom'),
                    label: isPreset ? context.tr('khatma.customDays') : _days1(_days),
                    selected: !isPreset,
                    onTap: _customDays,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _dateTile(const Key('khatma-start-date'), context.tr('khatma.startDate'), _date(context, _start), _pickStart)),
                  const SizedBox(width: 10),
                  Expanded(child: _dateTile(const Key('khatma-end-date'), context.tr('khatma.endDate'), _date(context, _end), _pickEnd)),
                ],
              ),
              _label(context.tr('khatma.split')),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in KhatmaSplit.values)
                    _chip(
                      key: Key('khatma-split-${s.name}'),
                      label: _splitName(context, s),
                      selected: _split == s,
                      onTap: () => setState(() => _split = s),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              GlassCard(
                key: const Key('khatma-preview'),
                radius: 18,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.tr('khatma.preview'),
                        style: TextStyle(fontFamily: kUiFont, fontSize: 14, fontWeight: FontWeight.w700, color: p.accentText)),
                    const SizedBox(height: 4),
                    Text(context.tr('khatma.avgPages', {'n': avg}),
                        key: const Key('khatma-avg'),
                        style: TextStyle(fontFamily: kUiFont, fontSize: 16, color: p.text)),
                    const SizedBox(height: 8),
                    for (var d = 1; d <= plan.days && d <= 3; d++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          '${context.tr('khatma.day', {'n': d})}: ${context.tr('khatma.pagesRange', {'a': plan.startOf(d), 'b': plan.endOf(d)})}',
                          style: TextStyle(fontFamily: kUiFont, fontSize: 14, color: p.textMuted),
                        ),
                      ),
                    const SizedBox(height: 4),
                    Text(context.tr('khatma.splitInfo'),
                        style: TextStyle(fontFamily: kUiFont, fontSize: 12.5, color: p.textMuted)),
                  ],
                ),
              ),
              _label(context.tr('khatma.remind')),
              GlassCard(
                radius: 18,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                child: Column(
                  children: [
                    SwitchListTile(
                      key: const Key('khatma-remind'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(context.tr('khatma.remind'),
                          style: TextStyle(fontFamily: kUiFont, fontSize: 16, color: p.text)),
                      value: _remind,
                      onChanged: _toggleRemind,
                    ),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOut,
                      child: _remind
                          ? ListTile(
                              key: const Key('khatma-time'),
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(Icons.alarm_rounded, color: p.accentText),
                              title: Text(context.tr('khatma.remindAt'),
                                  style: TextStyle(fontFamily: kUiFont, fontSize: 15, color: p.text)),
                              trailing: Text(_time(context, _minutes),
                                  style: TextStyle(
                                      fontFamily: kUiFont, fontSize: 18, fontWeight: FontWeight.w700, color: p.accentText)),
                              onTap: _pickTime,
                            )
                          : const SizedBox(width: double.infinity),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              GoldButton(
                key: const Key('khatma-create'),
                label: context.tr('khatma.create'),
                icon: Icons.check_rounded,
                onPressed: _saving ? null : _create,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _days1(int n) => _daysLabel(context, n);
}

// ───────────────────────── تفاصيل ختمة ─────────────────────────

class KhatmaDetailScreen extends StatelessWidget {
  final String id;
  const KhatmaDetailScreen({super.key, required this.id});

  Future<void> _delete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.tr('khatma.delete')),
        content: Text(ctx.tr('khatma.deleteConfirm')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.tr('common.cancel'))),
          TextButton(
            key: const Key('khatma-delete-yes'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(ctx.tr('khatma.delete')),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await KhatmaRepository.instance.delete(id);
      if (context.mounted) Navigator.of(context).pop();
    }
  }

  Future<void> _editEnd(BuildContext context, Khatma k, int day) async {
    final r = k.plan.endRange(day);
    var value = k.plan.endOf(day).clamp(r.min, r.max);
    final picked = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${ctx.tr('khatma.editEnd')} — ${ctx.tr('khatma.day', {'n': day})}',
                  style: const TextStyle(fontFamily: kUiFont, fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(ctx.tr('khatma.editEndHint'), style: const TextStyle(fontFamily: kUiFont, fontSize: 13)),
              const SizedBox(height: 12),
              Text(ctx.tr('khatma.lastPage', {'n': value}),
                  key: const Key('khatma-edit-value'),
                  style: const TextStyle(fontFamily: kUiFont, fontSize: 20, fontWeight: FontWeight.w700)),
              Slider(
                key: const Key('khatma-edit-slider'),
                min: r.min.toDouble(),
                max: r.max.toDouble(),
                divisions: r.max > r.min ? r.max - r.min : null,
                value: value.toDouble(),
                onChanged: r.max > r.min ? (v) => setS(() => value = v.round()) : null,
              ),
              Row(
                children: [
                  Expanded(
                    child: TextButton(onPressed: () => Navigator.pop(ctx), child: Text(ctx.tr('common.cancel'))),
                  ),
                  Expanded(
                    child: FilledButton(
                      key: const Key('khatma-edit-save'),
                      onPressed: () => Navigator.pop(ctx, value),
                      child: Text(ctx.tr('common.save')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (picked != null && picked != k.plan.endOf(day)) {
      await KhatmaRepository.instance.update(
        k.copyWith(plan: k.plan.withEnd(day, picked), split: KhatmaSplit.free),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return UsageScope(
      feature: 'khatma',
      child: ValueListenableBuilder<KhatmaList>(
      valueListenable: KhatmaRepository.instance.list,
      builder: (context, list, _) {
        final k = list.byId(id);
        if (k == null) {
          return Scaffold(
            appBar: AppBar(title: Text(context.tr('khatma.title'))),
            body: const AyahBackground(child: SizedBox.expand()),
          );
        }
        final now = DateTime.now();
        final today = k.finished || !k.hasStarted(now) ? null : k.nextUndoneDay;
        return Scaffold(
          extendBodyBehindAppBar: true,
          appBar: AppBar(
            title: Text(k.name),
            actions: [
              IconButton(
                key: const Key('khatma-delete'),
                tooltip: context.tr('khatma.delete'),
                onPressed: () => _delete(context),
                icon: const Icon(Icons.delete_outline_rounded),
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
                    key: const Key('khatma-summary'),
                    child: Row(
                      children: [
                        _Ring(
                          value: k.progress,
                          size: 86,
                          child: Text(context.tr('common.percent', {'p': (k.progress * 100).round()}),
                              style: TextStyle(fontFamily: kUiFont, fontSize: 18, fontWeight: FontWeight.w700, color: p.text)),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(context.tr('khatma.progress', {'read': k.pagesRead, 'total': kMushafPages}),
                                  style: TextStyle(fontFamily: kUiFont, fontSize: 16, fontWeight: FontWeight.w700, color: p.text)),
                              const SizedBox(height: 4),
                              Text(
                                  '${_date(context, k.start)}  →  ${_date(context, k.end)}  ·  ${_daysLabel(context, k.days)}',
                                  style: TextStyle(fontFamily: kUiFont, fontSize: 12.5, color: p.textMuted)),
                              const SizedBox(height: 4),
                              Text(_status(context, k, now),
                                  key: const Key('khatma-status'),
                                  style: TextStyle(fontFamily: kUiFont, fontSize: 13.5, color: p.accentText)),
                              if (k.reminderMinutes != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Row(children: [
                                    Icon(Icons.alarm_rounded, size: 15, color: p.textMuted),
                                    const SizedBox(width: 4),
                                    Text(_time(context, k.reminderMinutes!),
                                        style: TextStyle(fontFamily: kUiFont, fontSize: 12.5, color: p.textMuted)),
                                  ]),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (today != null) ...[
                    const SizedBox(height: 14),
                    GlassCard(
                      key: const Key('khatma-today'),
                      highlight: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(context.tr('khatma.today'),
                              style: TextStyle(fontFamily: kUiFont, fontSize: 14, color: p.accentText)),
                          const SizedBox(height: 4),
                          Text(
                              '${context.tr('khatma.day', {'n': today})} · ${context.tr('khatma.pagesRange', {'a': k.plan.startOf(today), 'b': k.plan.endOf(today)})}',
                              style: TextStyle(fontFamily: kUiFont, fontSize: 18, fontWeight: FontWeight.w700, color: p.text)),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: GoldOutlineButton(
                                  key: const Key('khatma-open-today'),
                                  label: context.tr('khatma.openMushaf'),
                                  icon: Icons.menu_book_rounded,
                                  onPressed: () => _openReader(context, k.plan.startOf(today)),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: GoldButton(
                                  key: const Key('khatma-today-done'),
                                  label: context.tr('khatma.markDone'),
                                  icon: Icons.check_rounded,
                                  height: 50,
                                  fontSize: 14,
                                  onPressed: () {
                                    HapticFeedback.mediumImpact();
                                    KhatmaRepository.instance.toggleDay(k.id, today);
                                  },
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  SectionTitle(context.tr('khatma.schedule')),
                  const SizedBox(height: 10),
                  for (var d = 1; d <= k.days; d++) ...[
                    _DayRow(khatma: k, day: d, now: now, onEdit: () => _editEnd(context, k, d)),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
            ),
          ),
        );
      },
      ),
    );
  }
}

class _DayRow extends StatelessWidget {
  final Khatma khatma;
  final int day;
  final DateTime now;
  final VoidCallback onEdit;
  const _DayRow({required this.khatma, required this.day, required this.now, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final k = khatma;
    final done = k.doneDays.contains(day);
    final isToday = k.dayOn(now) == day;
    final late = !done && k.dayOn(now) > day;
    return GlassCard(
      key: Key('khatma-day-$day'),
      radius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      borderColor: isToday ? p.accent : null,
      onTap: () => _openReader(context, k.plan.startOf(day)),
      child: Row(
        children: [
          IconButton(
            key: Key('khatma-check-$day'),
            onPressed: () {
              HapticFeedback.selectionClick();
              KhatmaRepository.instance.toggleDay(k.id, day);
            },
            tooltip: done ? context.tr('khatma.undo') : context.tr('khatma.markDay'),
            icon: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Icon(
                done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                key: ValueKey(done),
                color: done ? p.accent : (late ? Colors.orangeAccent : p.textMuted),
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${context.tr('khatma.day', {'n': day})} · ${_date(context, addDays(k.start, day - 1))}',
                    style: TextStyle(fontFamily: kUiFont, fontSize: 14, fontWeight: FontWeight.w700, color: p.text)),
                Text(
                    '${context.tr('khatma.pagesRange', {'a': k.plan.startOf(day), 'b': k.plan.endOf(day)})} (${context.tr('khatma.pageCount', {'n': k.plan.pagesOf(day)})})',
                    style: TextStyle(fontFamily: kUiFont, fontSize: 12.5, color: p.textMuted)),
              ],
            ),
          ),
          if (day < k.days)
            IconButton(
              key: Key('khatma-edit-$day'),
              tooltip: context.tr('khatma.editEnd'),
              onPressed: onEdit,
              icon: Icon(Icons.tune_rounded, color: p.accentText),
            ),
        ],
      ),
    );
  }
}
