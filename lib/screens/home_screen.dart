// الشاشة الرئيسية — نسخة "worship-lite" (مؤقتة، طلب أنس 2026-12-12): نسخة
// مبسّطة للاستخدام الشخصي بس: مصحفي + الأذكار + الأدعية + الأسماء الحسنى +
// الدليل + المسبحة + الإعدادات. خانة "النسخ التلقائي لآيات القرآن" والاستوديو
// والمحرر ومشاريعي وزر الإضافة بالشريط السفلي كلهم محذوفون من الواجهة تمامًا.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/strings.dart';
import '../profile/user_profile.dart';
import '../projects/project_media.dart';
import '../ui/app_settings.dart';
import 'sources_screen.dart';
import '../ui/app_theme.dart';
import '../ui/ayah_widgets.dart';
import '../ui/language_picker.dart';
import 'about_developer_screen.dart';
import 'adhkar_screen.dart';
import 'duas_screen.dart';
import 'mushaf/mushaf_home_page.dart';
import 'profile_editor.dart';
import 'guide_screen.dart';
import 'names_screen.dart';
import 'stats_screen.dart';
import 'tasbih_screen.dart';

/// الهيكل: صفحات (الرئيسية، مصحفي، الإعدادات) + شريط تنقّل سفلي زجاجي.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  bool _mushafOpened = false;

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: p.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        extendBody: true,
        body: AyahBackground(
          child: SafeArea(
            bottom: false,
            child: _FadeIndexedStack(
              index: _tab,
              children: [
                HomePage(
                  onOpenMushaf: () => setState(() {
                    _tab = 1;
                    _mushafOpened = true;
                  }),
                ),
                // مصحفي (يوم 11): بيتبنى أول ما يفتحه المستخدم بس.
                _tab == 1 || _mushafOpened ? const MushafHomePage() : const SizedBox.shrink(),
                const SettingsPage(),
              ],
            ),
          ),
        ),
        bottomNavigationBar: _BottomBar(
          index: _tab,
          onTab: (i) => setState(() {
            _tab = i;
            if (i == 1) _mushafOpened = true;
          }),
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTab;
  const _BottomBar({required this.index, required this.onTab});

  // مقاسات ثابتة كي يُحسب مكان الإطار الذهبي المنزلق بدقة.
  static const double _barH = 74, _iconW = 54, _iconH = 34, _gap = 3, _labelH = 17;

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    const dur = Duration(milliseconds: 280);
    Widget item(int i, IconData icon, IconData active, String label) {
      final on = index == i;
      return Expanded(
        child: InkResponse(
          key: ValueKey('nav-$i'),
          onTap: () {
            HapticFeedback.selectionClick();
            onTab(i);
          },
          radius: 36,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: _iconW,
                height: _iconH,
                child: Center(
                  child: AnimatedSwitcher(
                    duration: dur,
                    switchInCurve: Curves.easeOutBack,
                    switchOutCurve: Curves.easeIn,
                    transitionBuilder: (c, a) => FadeTransition(
                      opacity: a,
                      child: ScaleTransition(scale: Tween(begin: 0.7, end: 1.0).animate(a), child: c),
                    ),
                    child: TweenAnimationBuilder<Color?>(
                      key: ValueKey(on),
                      tween: ColorTween(end: on ? AyahColors.gold : p.textMuted),
                      duration: dur,
                      builder: (_, c, __) => Icon(on ? active : icon, size: 26, color: c),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: _gap),
              SizedBox(
                height: _labelH,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: TweenAnimationBuilder<Color?>(
                    tween: ColorTween(end: on ? p.accentText : p.textMuted),
                    duration: dur,
                    builder: (_, c, __) => FitText(label,
                        alignment: Alignment.center,
                        style: TextStyle(
                            fontFamily: kUiFont,
                            fontSize: 11,
                            fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                            color: c)),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
        child: Container(
          height: _barH,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            color: p.dark ? const Color(0xF20A2C21) : const Color(0xF7FFFBF0),
            border: Border.all(color: p.cardBorder.withValues(alpha: 0.5)),
            boxShadow: const [
              BoxShadow(color: Color(0x66000000), blurRadius: 24, offset: Offset(0, 8)),
            ],
          ),
          child: LayoutBuilder(builder: (context, box) {
            final w = box.maxWidth, h = box.maxHeight;
            final slot = w / 3;
            // ثلاث خانات بالتساوي: الرئيسية، مصحفي، الإعدادات (نسخة worship-lite).
            final start = index * slot;
            final rtl = Directionality.of(context) == TextDirection.rtl;
            final x = rtl ? w - start - slot : start;
            return Stack(
              children: [
                _SlidingPill(
                  left: x + (slot - _iconW) / 2,
                  top: (h - (_iconH + _gap + _labelH)) / 2,
                  width: _iconW,
                  height: _iconH,
                ),
                Row(
                  children: [
                    item(0, Icons.home_outlined, Icons.home_rounded, context.tr('nav.home')),
                    item(1, Icons.menu_book_outlined, Icons.menu_book_rounded, context.tr('nav.mushaf')),
                    item(2, Icons.settings_outlined, Icons.settings_rounded, context.tr('nav.settings')),
                  ],
                ),
              ],
            );
          }),
        ),
      ),
    );
  }
}

/// الخلفية الذهبية للخانة المختارة بالشريط السفلي (طلب أنس 2026-12-01): خلفية
/// واحدة **تنزلق** من الخانة القديمة إلى الجديدة بدل أن تختفي وتظهر، وتتمدّد
/// قليلًا في منتصف الطريق ثم تعود، والحركة كلها رسم فقط (بلا إعادة بناء الشريط).
class _SlidingPill extends StatefulWidget {
  final double left, top, width, height;
  const _SlidingPill({required this.left, required this.top, required this.width, required this.height});

  @override
  State<_SlidingPill> createState() => _SlidingPillState();
}

class _SlidingPillState extends State<_SlidingPill> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 420), value: 1);
  late double _from = widget.left;
  late double _to = widget.left;

  double get _leftNow => _rect(_c.value).$1;

  /// (يسار، يمين) الإطار عند لحظة [t]: المركز يتحرك بمنحنى ناعم (يبدأ ويتوقف
  /// بلطف)، والعرض يزيد قليلًا في منتصف الطريق (حتى 30px) ثم يعود.
  (double, double) _rect(double t) {
    final w = widget.width;
    final m = Curves.easeInOutCubic.transform(t);
    final c = _from + (_to - _from) * m + w / 2;
    final dist = (_to - _from).abs();
    final extra = 30 * math.sin(math.pi * t) * (dist / (w * 3)).clamp(0.0, 1.0);
    // الزيادة نحو جهة الحركة أكثر قليلًا (إحساس الاندفاع).
    final dir = (_to - _from).sign;
    return (c - w / 2 - extra * (0.5 - 0.2 * dir), c + w / 2 + extra * (0.5 + 0.2 * dir));
  }

  @override
  void didUpdateWidget(covariant _SlidingPill old) {
    super.didUpdateWidget(old);
    if ((widget.left - _to).abs() > 0.5) {
      // من الموضع الحالي (حتى لو كانت حركة سابقة لم تنتهِ).
      _from = _c.isAnimating ? _leftNow : _to;
      _to = widget.left;
      // تغيّر المقاس (تدوير الشاشة) بلا حركة.
      if (old.top != widget.top || old.width != widget.width) {
        _from = _to;
        _c.value = 1;
      } else {
        _c.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Positioned.fill(
        child: IgnorePointer(
          child: RepaintBoundary(
            child: CustomPaint(
              key: const ValueKey('nav-pill'),
              painter: _PillPainter(this),
            ),
          ),
        ),
      );
}

class _PillPainter extends CustomPainter {
  final _SlidingPillState s;
  _PillPainter(this.s) : super(repaint: s._c);

  @override
  void paint(Canvas canvas, Size size) {
    final (l, r) = s._rect(s._c.value);
    final w = s.widget;
    // أثناء التمدّد ينخفض الارتفاع قليلًا (إحساس المرونة).
    final stretch = ((r - l) / w.width - 1).clamp(0.0, 3.0);
    final hh = w.height * (1 - 0.08 * stretch.clamp(0.0, 1.0));
    final rect = Rect.fromLTWH(l, w.top + (w.height - hh) / 2, r - l, hh);
    final rr = RRect.fromRectAndRadius(rect, Radius.circular(hh / 2));
    canvas.drawRRect(rr, Paint()..color = AyahColors.gold.withValues(alpha: 0.16));
    canvas.drawRRect(
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = AyahColors.gold.withValues(alpha: 0.28));
  }

  @override
  bool shouldRepaint(covariant _PillPainter old) => true;
}

/// يبدّل صفحات الشريط السفلي بتلاشٍ قصير مع صعود خفيف، مع إبقاء حالة كل صفحة
/// (مثل IndexedStack): الصفحات غير الظاهرة خارج الرسم ومتوقفة الحركات.
class _FadeIndexedStack extends StatefulWidget {
  final int index;
  final List<Widget> children;
  const _FadeIndexedStack({required this.index, required this.children});

  @override
  State<_FadeIndexedStack> createState() => _FadeIndexedStackState();
}

class _FadeIndexedStackState extends State<_FadeIndexedStack> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 240), value: 1)
    ..addStatusListener((st) {
      if (st == AnimationStatus.completed && _prev != null) setState(() => _prev = null);
    });
  int? _prev;

  @override
  void didUpdateWidget(covariant _FadeIndexedStack old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) {
      _prev = old.index;
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  late final Animation<double> _in = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
  late final Animation<double> _out = ReverseAnimation(CurvedAnimation(parent: _c, curve: const Interval(0, 0.6)));
  late final Animation<Offset> _rise =
      Tween(begin: const Offset(0, 0.012), end: Offset.zero).animate(_in);

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        for (var i = 0; i < widget.children.length; i++)
          () {
            final cur = i == widget.index, prev = i == _prev;
            final shown = cur || prev;
            return KeyedSubtree(
              key: ValueKey('tab-$i'),
              child: Offstage(
                offstage: !shown,
                child: TickerMode(
                  enabled: shown,
                  child: IgnorePointer(
                    ignoring: !cur,
                    child: FadeTransition(
                      opacity: cur ? _in : (prev ? _out : kAlwaysCompleteAnimation),
                      child: SlideTransition(
                        position: cur ? _rise : _kZeroOffset,
                        child: widget.children[i],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }(),
      ],
    );
  }
}

const Animation<Offset> _kZeroOffset = AlwaysStoppedAnimation<Offset>(Offset.zero);

/// الصفحة الرئيسية (يوم 12): الخياران الكبيران ← خط متقطّع ← المشاريع الأخيرة
/// ← خط متقطّع ← مساحة محجوزة.
class HomePage extends StatelessWidget {
  final VoidCallback? onOpenMushaf;
  const HomePage({super.key, this.onOpenMushaf});

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          sliver: SliverToBoxAdapter(
            child: Row(
              children: [
                // الشعار بحلقة ذهبية (مكان صورة الحساب لحد يوم 15).
                Container(
                  width: 56,
                  height: 56,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AyahColors.deep,
                    border: Border.all(color: AyahColors.gold, width: 2),
                    boxShadow: [
                      BoxShadow(color: AyahColors.gold.withValues(alpha: 0.3), blurRadius: 14),
                    ],
                  ),
                  child: const AyahLogo(size: 40),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // "أهلًا يا {الاسم}" (يوم 11، من ملف المستخدم المحلي).
                      ValueListenableBuilder<UserProfile?>(
                        valueListenable: AppSettings.profile,
                        builder: (_, prof, __) => FitText(
                            prof == null
                                ? context.tr('app.name')
                                : context.tr('home.hello', {'name': prof.name}),
                            style: TextStyle(
                                fontFamily: kUiFont,
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                color: p.text)),
                      ),
                      Text(context.tr('home.tagline'),
                          style: TextStyle(fontFamily: kUiFont, fontSize: 12, color: p.textMuted)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 84,
                  child: FittedBox(
                    child: ValueListenableBuilder<bool>(
                      valueListenable: AppSettings.dark,
                      builder: (_, dark, __) =>
                          ThemeModeToggle(dark: dark, onChanged: AppSettings.setDark),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        // ── الصفحة الأولى: مصحفي (نسخة worship-lite: بدون خانة النسخ التلقائي) ──
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          sliver: SliverToBoxAdapter(child: MushafFeatureCard(onOpen: onOpenMushaf)),
        ),
        const SliverPadding(
          padding: EdgeInsets.fromLTRB(28, 30, 28, 4),
          sliver: SliverToBoxAdapter(child: OrnamentDivider(key: ValueKey('home-divider-1'))),
        ),
        // ── الصفحة الثانية: أذكار الصباح والمساء (بدل مشاريع القرآن الأخيرة، طلب أنس
        // 2026-12-01؛ المشاريع بتبويب "مشاريعي") ──
        const SliverPadding(
          padding: EdgeInsets.fromLTRB(20, 18, 20, 0),
          sliver: SliverToBoxAdapter(child: AdhkarFeatureCard()),
        ),
        const SliverPadding(
          padding: EdgeInsets.fromLTRB(28, 30, 28, 4),
          sliver: SliverToBoxAdapter(child: OrnamentDivider(key: ValueKey('home-divider-2'))),
        ),
        // ── الصفحة الثالثة: الأدعية (طلب أنس 2026-12-02) ──
        const SliverPadding(
          padding: EdgeInsets.fromLTRB(20, 18, 20, 0),
          sliver: SliverToBoxAdapter(child: DuasFeatureCard()),
        ),
        const SliverPadding(
          padding: EdgeInsets.fromLTRB(28, 30, 28, 4),
          sliver: SliverToBoxAdapter(child: OrnamentDivider(key: ValueKey('home-divider-3'))),
        ),
        // ── الإحصائيات (طلب أنس 2026-12-02) ──
        const SliverPadding(
          padding: EdgeInsets.fromLTRB(20, 18, 20, 0),
          sliver: SliverToBoxAdapter(child: StatsFeatureCard()),
        ),
        // ── أسماء الله الحسنى + دليل الصلاة والحج والعمرة (يوم 14، طلب أنس): مربّعان
        // جنب بعض تحت الإحصائيات بدل شريطين طويلين ──
        const SliverPadding(
          padding: EdgeInsets.fromLTRB(20, 14, 20, 0),
          sliver: SliverToBoxAdapter(
            child: IntrinsicHeight(
              child: Row(
                key: ValueKey('home-names-guide-row'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: NamesFeatureCard()),
                  SizedBox(width: 14),
                  Expanded(child: GuideFeatureCard()),
                ],
              ),
            ),
          ),
        ),
        const SliverPadding(
          padding: EdgeInsets.fromLTRB(28, 30, 28, 4),
          sliver: SliverToBoxAdapter(child: OrnamentDivider(key: ValueKey('home-divider-4'))),
        ),
        // ── المسبحة الإلكترونية (طلب أنس 2026-12-02) ──
        const SliverPadding(
          padding: EdgeInsets.fromLTRB(20, 18, 20, 0),
          sliver: SliverToBoxAdapter(child: TasbihFeatureCard()),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 100)),
      ],
    );
  }
}

/// خيار "مصحفي": شعار يدل على القرآن الكريم (نجمة ثمانية ذهبية حول مصحف
/// مفتوح) + وصف قصير. يفتح تبويب "مصحفي".
class MushafFeatureCard extends StatelessWidget {
  final VoidCallback? onOpen;
  const MushafFeatureCard({super.key, this.onOpen});

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return GlassCard(
      key: const ValueKey('home-mushaf-card'),
      padding: const EdgeInsets.fromLTRB(18, 18, 16, 18),
      onTap: onOpen,
      child: Row(
        children: [
          const _QuranEmblem(size: 76),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(context.tr('nav.mushaf'),
                        style: TextStyle(
                            fontFamily: kUiFont,
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: p.text)),
                    AyahTag(context.tr('home.mushafBadge')),
                  ],
                ),
                const SizedBox(height: 6),
                Text(context.tr('home.mushafDesc'),
                    style: TextStyle(
                        fontFamily: kUiFont, fontSize: 13, height: 1.45, color: p.textMuted)),
              ],
            ),
          ),
          const SizedBox(width: 6),
          // تنقلب تلقائيًا مع اتجاه اللغة (matchTextDirection).
          Icon(Icons.chevron_right_rounded, color: p.accentText, size: 28),
        ],
      ),
    );
  }
}

/// شعار "مصحفي": نجمة ثمانية (۞) ذهبية حول أيقونة مصحف مفتوح.
class _QuranEmblem extends StatelessWidget {
  final double size;
  const _QuranEmblem({required this.size});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _StarPainter(),
          child: Center(
            child: ShaderMask(
              shaderCallback: (r) => AyahColors.goldVertical.createShader(r),
              child: Icon(Icons.menu_book_rounded, size: size * 0.42, color: Colors.white),
            ),
          ),
        ),
      );
}

class _StarPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 * 0.9;
    final side = r * math.sqrt2;
    Path square(double angle) {
      final path = Path();
      for (var i = 0; i < 4; i++) {
        final a = angle + i * math.pi / 2 + math.pi / 4;
        final pt = c + Offset(math.cos(a), math.sin(a)) * (side / math.sqrt2);
        i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
      }
      return path..close();
    }

    final star = Path.combine(PathOperation.union, square(0), square(math.pi / 4));
    final rect = Offset.zero & size;
    canvas.drawPath(
        star,
        Paint()
          ..shader = RadialGradient(colors: [
            AyahColors.gold.withValues(alpha: 0.30),
            AyahColors.gold.withValues(alpha: 0.08),
          ]).createShader(rect));
    canvas.drawPath(
        star,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..shader = AyahColors.goldVertical.createShader(rect));
    canvas.drawCircle(
        c,
        r * 0.62,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = AyahColors.gold.withValues(alpha: 0.55));
  }

  @override
  bool shouldRepaint(covariant _StarPainter old) => false;
}

/// فاصل بين "صفحات" الرئيسية: خط ذهبي متقطّع بنقطة معيّن مزخرفة بالنص.
class OrnamentDivider extends StatelessWidget {
  const OrnamentDivider({super.key});

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return SizedBox(
      height: 18,
      child: CustomPaint(painter: _OrnamentPainter(p.accent.withValues(alpha: 0.7))),
    );
  }
}

class _OrnamentPainter extends CustomPainter {
  final Color color;
  _OrnamentPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final cx = size.width / 2;
    final line = Paint()
      ..color = color
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    const dash = 7.0, gap = 6.0, hole = 16.0;
    for (var x = 0.0; x < size.width; x += dash + gap) {
      final x2 = math.min(x + dash, size.width);
      if (x2 > cx - hole && x < cx + hole) continue;
      canvas.drawLine(Offset(x, y), Offset(x2, y), line);
    }
    final d = Path()
      ..moveTo(cx, y - 6)
      ..lineTo(cx + 6, y)
      ..lineTo(cx, y + 6)
      ..lineTo(cx - 6, y)
      ..close();
    canvas.drawPath(d, Paint()..color = AyahColors.gold);
    canvas.drawCircle(Offset(cx - 11, y), 1.8, Paint()..color = color);
    canvas.drawCircle(Offset(cx + 11, y), 1.8, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _OrnamentPainter old) => old.color != color;
}

/// الإعدادات: الملف الشخصي، المظهر واللغة والمصادر، وعن صانع التطبيق.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    Widget tile(IconData icon, String title, String? sub, {Widget? trailing, VoidCallback? onTap}) =>
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 6),
          leading: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AyahColors.gold.withValues(alpha: 0.14),
            ),
            child: Icon(icon, color: p.accentText, size: 22),
          ),
          title: Text(title),
          subtitle: sub == null ? null : Text(sub),
          trailing: trailing,
          onTap: onTap,
        );
    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 130),
      children: [
        Text(context.tr('nav.settings'),
            style: TextStyle(
                fontFamily: kUiFont, fontSize: 28, fontWeight: FontWeight.w700, color: p.text)),
        const SizedBox(height: 18),
        // الملف الشخصي (يوم 11): الاسم والعمر، محلي بس.
        ValueListenableBuilder<UserProfile?>(
          valueListenable: AppSettings.profile,
          builder: (_, prof, __) => GlassCard(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
            child: tile(
              Icons.person_rounded,
              prof == null ? context.tr('settings.profile') : prof.name,
              prof == null
                  ? context.tr('settings.profileSub')
                  : context.tr('settings.age', {'n': prof.age}),
              trailing: Icon(Icons.edit_rounded, color: p.textMuted, size: 20),
              onTap: () => showProfileEditor(context),
            ),
          ),
        ),
        const SizedBox(height: 16),
        GlassCard(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
          child: Column(
            children: [
              ValueListenableBuilder<bool>(
                valueListenable: AppSettings.dark,
                builder: (_, dark, __) => tile(
                  dark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                  context.tr('settings.appearance'),
                  dark ? context.tr('settings.dark') : context.tr('settings.light'),
                  trailing: ThemeModeToggle(dark: dark, onChanged: AppSettings.setDark),
                ),
              ),
              const Divider(height: 1),
              tile(Icons.translate_rounded, context.tr('lang.title'), context.appLang.nativeName,
                  trailing: Icon(Icons.expand_more_rounded, color: p.textMuted),
                  onTap: () => showLanguageSheet(context)),
              const Divider(height: 1),
              tile(Icons.menu_book_rounded, context.tr('settings.sources'),
                  context.tr('settings.sourcesSub'),
                  onTap: () => Navigator.of(context)
                      .push(MaterialPageRoute<void>(builder: (_) => const SourcesScreen()))),
              const Divider(height: 1),
              // يوم 13: المساحة التي تشغلها ملفات المشاريع المنسوخة.
              ValueListenableBuilder<int>(
                valueListenable: AppSettings.projectsRevision,
                builder: (_, __, ___) => FutureBuilder<int>(
                  future: AppSettings.projects().then((st) => dirBytes(st.mediaRoot)),
                  builder: (context, snap) => tile(
                    Icons.sd_storage_rounded,
                    context.tr('settings.storage'),
                    snap.hasData
                        ? context.tr('settings.storageSub', {'mb': context.strings.digits((snap.data! / (1024 * 1024)).toStringAsFixed(1))})
                        : null,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        // عن صانع التطبيق (طلب أنس 2026-11-29).
        const AboutDeveloperCard(),
        const SizedBox(height: 28),
        Center(child: Opacity(opacity: 0.8, child: const AyahLogo(size: 90))),
        const SizedBox(height: 6),
        Center(
          child: Text(context.tr('settings.version'),
              style: TextStyle(fontFamily: kUiFont, fontSize: 12, color: p.textMuted)),
        ),
      ],
    );
  }
}
