// يوم 14 (طلب أنس 2026-12-11): صفحة "النسخ التلقائي لآيات القرآن"، تُفتح من زر
// تحت "مصحفي" بالرئيسية. بالترتيب: زرّا "تحميل ملف" و"صوّر مقطعًا الآن"، ثم
// دقائق التصدير (المستخدم والمتبقي بوحداتها)، ثم الاشتراكات بأسعارها
// ومواصفاتها (زر "اشترك" = قريبًا، بلا أي كود دفع قبل يوم 17)، ثم الخطة
// المجانية وما استُخدم منها. اللون: الفيروزي الغامق نفسه لعدّاد الأذكار الثابت.
//
// العدّاد عرض فقط (محلي مؤقت لحد يوم 16): لا يمنح دقائق ولا يمنع تصديرًا.
import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../minutes/export_minutes.dart';
import '../minutes/plans.dart';
import '../ui/app_settings.dart';
import '../ui/app_theme.dart';
import '../ui/ayah_widgets.dart';
import 'home_screen.dart';

/// فيروزي عدّاد الأذكار الثابت (pinned_counter.dart).
const kAutoTeal = Color(0xFF2BB5A0);

class AutoTranscribeScreen extends StatefulWidget {
  const AutoTranscribeScreen({super.key});

  @override
  State<AutoTranscribeScreen> createState() => _AutoTranscribeScreenState();
}

class _AutoTranscribeScreenState extends State<AutoTranscribeScreen> {
  ExportMinutesStore? _store;

  @override
  void initState() {
    super.initState();
    AppSettings.minutes().then((s) {
      if (mounted) setState(() => _store = s);
    }).catchError((_) {});
  }

  void _soon() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(context.tr('minutes.soon'))));
  }

  @override
  Widget build(BuildContext context) {
    final st = _store;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: FitText(context.tr('home.autoTitle'))),
      body: AyahBackground(
        child: SafeArea(
          child: st == null
              ? _body(context, null)
              : ValueListenableBuilder<ExportMinutes>(
                  valueListenable: st.value,
                  builder: (context, m, _) => _body(context, m),
                ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, ExportMinutes? m) {
    final s = context.strings;
    final usedSec = m == null ? 0.0 : m.at(DateTime.now()).seconds;
    const totalSec = kFreeMinutes * 60.0;
    final leftSec = (totalSec - usedSec).clamp(0.0, totalSec);
    final used = formatDuration(s, usedSec);
    final left = formatDuration(s, leftSec);
    final total = formatDuration(s, totalSec);
    final frac = (usedSec / totalSec).clamp(0.0, 1.0);
    return ListView(
      key: const Key('auto-list'),
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
      children: [
        // 1) البدء: تحميل ملف أو تصوير.
        _TealPanel(
          key: const Key('auto-start'),
          strong: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                const AutoEmblem(size: 64),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(context.tr('auto.startTitle'), style: _h(context, 19)),
                    const SizedBox(height: 4),
                    Text(context.tr('home.autoDesc'), style: _muted(context, 12.5)),
                  ]),
                ),
              ]),
              const SizedBox(height: 16),
              GoldButton(
                key: const Key('auto-upload'),
                label: context.tr('auto.upload'),
                icon: Icons.cloud_upload_outlined,
                height: 54,
                fontSize: 18,
                onPressed: () => ProjectLauncher.pickFromGallery(context),
              ),
              const SizedBox(height: 10),
              GoldOutlineButton(
                key: const Key('auto-record'),
                label: context.tr('auto.record'),
                icon: Icons.videocam_outlined,
                onPressed: () => ProjectLauncher.recordFromCamera(context),
              ),
            ],
          ),
        ),
        // 2) دقائق التصدير.
        _SectionTitle(icon: Icons.timer_outlined, text: context.tr('auto.minutesTitle')),
        _TealPanel(
          key: const Key('auto-minutes'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              SizedBox(
                width: 104,
                height: 104,
                child: Stack(fit: StackFit.expand, children: [
                  CircularProgressIndicator(
                    key: const Key('auto-ring'),
                    value: frac,
                    strokeWidth: 10,
                    strokeCap: StrokeCap.round,
                    color: kAutoTeal,
                    backgroundColor: kAutoTeal.withValues(alpha: 0.16),
                  ),
                  Center(
                    child: Text(context.tr('common.percent', {'p': (frac * 100).round()}),
                        key: const Key('auto-percent'), style: _h(context, 22)),
                  ),
                ]),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _Stat(key: const Key('auto-used'), label: context.tr('auto.used'), value: used),
                  const SizedBox(height: 10),
                  _Stat(key: const Key('auto-left'), label: context.tr('auto.left'), value: left, strong: true),
                  const SizedBox(height: 6),
                  Text(context.tr('auto.ofTotal', {'t': total}), style: _muted(context, 12.5)),
                ]),
              ),
            ]),
            const SizedBox(height: 12),
            Text(context.tr('auto.renews'), style: _muted(context, 12.5)),
          ]),
        ),
        // 3) الاشتراكات.
        _SectionTitle(icon: Icons.workspace_premium_rounded, text: context.tr('auto.plansTitle')),
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(context.tr('auto.plansSub'), style: _muted(context, 12.5)),
        ),
        for (var i = 0; i < kPaidPlans.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _PlanCard(index: i, plan: kPaidPlans[i], onSubscribe: _soon),
          ),
        _TealPanel(
          key: const Key('auto-topup'),
          child: Row(children: [
            const Icon(Icons.add_circle_outline_rounded, color: kAutoTeal, size: 30),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(context.tr('auto.topupTitle'), style: _h(context, 16)),
                const SizedBox(height: 3),
                Text(context.tr('auto.topupDesc', {'n': kTopupMinutes, 'p': kTopupPrice}), style: _muted(context, 12.5)),
              ]),
            ),
            const SizedBox(width: 8),
            TextButton(key: const Key('auto-topup-buy'), onPressed: _soon, child: Text(context.tr('auto.buySoon'))),
          ]),
        ),
        // 4) الخطة المجانية وما استُخدم منها.
        _SectionTitle(icon: Icons.card_giftcard_rounded, text: context.tr('auto.freeTitle')),
        _TealPanel(
          key: const Key('auto-free'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Wrap(
              spacing: 10,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(context.tr('auto.free'), style: _h(context, 20)),
                AyahTag(context.tr('auto.current')),
              ],
            ),
            const SizedBox(height: 10),
            _Feature(context.tr('auto.freeMinutes', {'n': kFreeMinutes, 'c': kFreeClean, 'w': kFreeMarked})),
            _Feature(context.tr('auto.featQuality', {'q': kFreeQuality})),
            _Feature(context.tr('auto.featTranslation')),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                key: const Key('auto-free-bar'),
                value: frac,
                minHeight: 10,
                color: kAutoTeal,
                backgroundColor: kAutoTeal.withValues(alpha: 0.16),
              ),
            ),
            const SizedBox(height: 8),
            Text(context.tr('auto.freeUsage', {'u': used, 't': total}),
                key: const Key('auto-free-usage'), style: _muted(context, 13)),
          ]),
        ),
      ],
    );
  }
}

TextStyle _h(BuildContext context, double size) => TextStyle(
    fontFamily: kUiFont, fontSize: size, fontWeight: FontWeight.w700, height: 1.3, color: AyahPalette.of(context).text);

TextStyle _muted(BuildContext context, double size) =>
    TextStyle(fontFamily: kUiFont, fontSize: size, height: 1.5, color: AyahPalette.of(context).textMuted);

/// لوحة بالفيروزي الغامق (نفس صبغة عدّاد الأذكار فوق الخلفية).
class _TealPanel extends StatelessWidget {
  final Widget child;
  final bool strong;
  const _TealPanel({super.key, required this.child, this.strong = false});

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final a = p.dark ? (strong ? 0.26 : 0.18) : (strong ? 0.18 : 0.11);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [kAutoTeal.withValues(alpha: a), kAutoTeal.withValues(alpha: a * 0.45)],
        ),
        border: Border.all(color: kAutoTeal.withValues(alpha: strong ? 0.6 : 0.4)),
        boxShadow: [BoxShadow(color: kAutoTeal.withValues(alpha: strong ? 0.18 : 0.08), blurRadius: 18)],
      ),
      child: child,
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final IconData icon;
  final String text;
  const _SectionTitle({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 24, 4, 10),
        child: Row(children: [
          Icon(icon, color: kAutoTeal, size: 22),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: _h(context, 18))),
        ]),
      );
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final bool strong;
  const _Stat({super.key, required this.label, required this.value, this.strong = false});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: _muted(context, 12.5)),
        Text(value,
            style: _h(context, strong ? 19 : 16).copyWith(color: strong ? kAutoTeal : null)),
      ]);
}

class _Feature extends StatelessWidget {
  final String text;
  const _Feature(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Icons.check_circle_rounded, size: 18, color: kAutoTeal),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: _muted(context, 13.5).copyWith(color: AyahPalette.of(context).text))),
        ]),
      );
}

class _PlanCard extends StatelessWidget {
  final int index;
  final PaidPlan plan;
  final VoidCallback onSubscribe;
  const _PlanCard({required this.index, required this.plan, required this.onSubscribe});

  @override
  Widget build(BuildContext context) {
    final top = index == kPaidPlans.length - 1;
    return _TealPanel(
      key: Key('auto-plan-$index'),
      strong: top,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(context.tr(plan.nameKey), style: _h(context, 18)),
        const SizedBox(height: 4),
        Text(context.tr('auto.perMonth', {'p': plan.monthly}),
            style: _h(context, 22).copyWith(color: AyahColors.gold)),
        Text(context.tr('auto.perYear', {'p': plan.yearly}), style: _muted(context, 12.5)),
        const SizedBox(height: 6),
        _Feature(context.tr('auto.featMinutes', {'n': plan.minutes})),
        _Feature(context.tr('auto.featQuality', {'q': plan.quality})),
        _Feature(context.tr('auto.featNoMark')),
        _Feature(context.tr('auto.featTranslation')),
        const SizedBox(height: 14),
        GoldOutlineButton(
          key: Key('auto-subscribe-$index'),
          label: context.tr('auto.subscribeSoon'),
          icon: Icons.lock_clock_outlined,
          onPressed: onSubscribe,
        ),
      ]),
    );
  }
}
