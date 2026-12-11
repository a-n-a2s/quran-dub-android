// الشاشة الرئيسية (طلب أنس 2026-11-29، يوم 12): ثلاث "صفحات" فوق بعض يفصلها
// خط متقطّع مزخرف:
//   1) خياران كبيران: "مصحفي" (القرآن الكريم) ثم "النسخ التلقائي لآيات القرآن"
//      (أكبر قليلًا، فيه تحميل الملف والتصوير).
//   2) "أذكار الصباح والمساء" (تفتح خيارين: الصباح والمساء).
//   3) مساحة محجوزة فارغة لإضافات لاحقة.
// وشريط تنقّل سفلي زجاجي بزر رفع ذهبي بالنص. كل النصوص بلغة الواجهة (l10n).
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../access/auto_access.dart';
import '../l10n/strings.dart';
import '../l10n/surah_names.dart';
import '../pipeline/project_input.dart';
import '../platform/camera_recorder.dart';
import '../platform/gallery_picker.dart';
import '../platform/video_info.dart';
import '../profile/user_profile.dart';
import '../projects/recent_projects.dart';
import '../ui/app_settings.dart';
import 'sources_screen.dart';
import '../minutes/export_minutes.dart';
import '../minutes/plans.dart';
import '../platform/video_exporter.dart';
import '../projects/project_media.dart';
import '../ui/app_theme.dart';
import '../ui/ayah_widgets.dart';
import '../ui/language_picker.dart';
import 'about_developer_screen.dart';
import 'adhkar_screen.dart';
import 'auto_transcribe_screen.dart';
import 'analysis_screen.dart';
import 'duas_screen.dart';
import 'mushaf/mushaf_home_page.dart';
import 'profile_editor.dart';
import 'guide_screen.dart';
import 'names_screen.dart';
import 'stats_screen.dart';
import 'tasbih_screen.dart';
import 'overlay_editor_screen.dart';

/// تشغيل مشروع جديد (من المعرض أو الكاميرا) أو فتح مشروع قديم. مشترك بين
/// الرئيسية وزر الرفع بالشريط السفلي.
class ProjectLauncher {
  ProjectLauncher._();

  static void _toast(BuildContext context, String m) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  static Future<void> _openAnalysis(
      BuildContext context, String videoPath, VideoSource source) async {
    try {
      final info = await VideoInfoReader.read(videoPath);
      if (!context.mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => AnalysisScreen(
          input: ProjectInput(videoPath: videoPath, source: source, videoInfo: info),
        ),
      ));
    } catch (e) {
      if (context.mounted) _toast(context, context.tr('launcher.videoInfoError', {'e': '$e'}));
    }
  }

  /// اختيار مقطع من المعرض (Photo Picker أو SAF، يوم 6) مع تقدّم النسخ.
  static Future<void> pickFromGallery(BuildContext context) async {
    final progress = ValueNotifier<GalleryCopyProgress?>(null);
    unawaited(showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        content: ValueListenableBuilder<GalleryCopyProgress?>(
          valueListenable: progress,
          builder: (_, p, __) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const GoldLoader(),
              const SizedBox(height: 18),
              Text(p?.fraction == null
                  ? ctx.tr('launcher.picking')
                  : ctx.tr('launcher.preparing', {'p': (p!.fraction! * 100).round()})),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(value: p?.fraction, minHeight: 6),
              ),
            ],
          ),
        ),
      ),
    ));
    try {
      final picked = await GalleryPicker.pickVideo(onProgress: (p) => progress.value = p);
      if (!context.mounted) return;
      Navigator.of(context).pop();
      if (picked == null) return;
      await _openAnalysis(context, picked.path, VideoSource.gallery);
    } catch (e) {
      if (context.mounted) {
        Navigator.of(context).pop();
        _toast(context, context.tr('launcher.galleryError', {'e': '$e'}));
      }
    }
  }

  /// تصوير مقطع (يوم 6): الصلاحيات وقت الحاجة بس.
  static Future<void> recordFromCamera(BuildContext context) async {
    try {
      final recorded = await CameraRecorder.recordVideo();
      if (recorded == null || !context.mounted) return;
      await _openAnalysis(context, recorded.path, VideoSource.camera);
    } on CameraPermissionDeniedException catch (e) {
      if (context.mounted) _toast(context, '$e');
    } on NoCameraAppException catch (e) {
      if (context.mounted) _toast(context, '$e');
    } catch (e) {
      if (context.mounted) _toast(context, context.tr('launcher.cameraError', {'e': '$e'}));
    }
  }

  /// قائمة سفلية: من المعرض أو تصوير.
  static Future<void> chooseSource(BuildContext context) async {
    final p = AyahPalette.of(context);
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(ctx.tr('nav.newProject'),
                  textAlign: TextAlign.center,
                  style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 6),
              Text(ctx.tr('launcher.hint'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.textMuted, fontSize: 13)),
              const SizedBox(height: 20),
              GoldButton(
                label: ctx.tr('launcher.fromGallery'),
                icon: Icons.video_library_rounded,
                onPressed: () => Navigator.pop(ctx, 'gallery'),
              ),
              const SizedBox(height: 12),
              GoldOutlineButton(
                label: ctx.tr('launcher.record'),
                icon: Icons.videocam_rounded,
                onPressed: () => Navigator.pop(ctx, 'camera'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!context.mounted) return;
    if (choice == 'gallery') await pickFromGallery(context);
    if (choice == 'camera') await recordFromCamera(context);
  }

  /// فتح مشروع قديم: مباشرة على المحرر لو نتيجة التحليل محفوظة، وإلا تحليل جديد.
  static Future<void> openRecent(BuildContext context, RecentProject project) async {
    var p = project;
    if (!File(p.videoPath).existsSync()) {
      final remove = await showAyahDialog<bool>(
        context,
        (ctx) => AlertDialog(
          title: Text(ctx.tr('recent.missingTitle')),
          content: Text(ctx.tr('recent.missingBody')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.tr('common.keep'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(ctx.tr('common.remove'))),
          ],
        ),
      );
      if (remove == true) {
        final store = await AppSettings.projects();
        await store.remove(p.id);
        AppSettings.projectsChanged();
      }
      return;
    }
    final store = await AppSettings.projects();
    // يوم 13 (ترحيل): مشروع قديم يعتمد على ملف خارج مجلده → ننقله/ننسخه إليه
    // مع ملف تعديلاته، فلا يضيع إن حُذفت نسخة cache لاحقًا.
    if (!isInside(p.videoPath, store.mediaRoot)) {
      try {
        final ext = p.externalAudioPath;
        final paths = await importProjectMedia(
          mediaDir: store.mediaDirFor(p.id),
          video: p.videoPath,
          audio: ext != null && File(ext).existsSync() ? ext : null,
          freeBytes: VideoExporter.freeBytes,
          movable: (x) => x.contains('/cache/'),
        );
        await migrateEditFile(store.dir.parent, p.videoPath, paths.video);
        await store.updatePaths(p.id, video: paths.video, audio: paths.audio);
        p = p.copyWith(videoPath: paths.video, externalAudioPath: paths.audio);
      } on NotEnoughSpaceException catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(context.tr('project.noSpace', {'mb': (e.neededBytes / (1024 * 1024)).ceil()}))));
        }
      } catch (_) {
        // يبقى المسار الأصلي.
      }
    }
    final segments = await store.loadAnalysis(p.id);
    unawaited(store.touch(p.id).then((_) => AppSettings.projectsChanged()));
    if (!context.mounted) return;
    if (segments == null) {
      await Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => AnalysisScreen(input: p.input)));
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => OverlayEditorScreen(input: p.input, segments: segments),
    ));
  }
}

/// الهيكل: صفحات (الرئيسية، المشاريع، الإعدادات) + شريط تنقّل سفلي زجاجي.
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
                  onSeeAll: () => setState(() => _tab = 1),
                  onOpenMushaf: () => setState(() {
                    _tab = 2;
                    _mushafOpened = true;
                  }),
                ),
                const ProjectsPage(),
                // مصحفي (يوم 11): بيتبنى أول ما يفتحه المستخدم بس.
                _tab == 2 || _mushafOpened ? const MushafHomePage() : const SizedBox.shrink(),
                const SettingsPage(),
              ],
            ),
          ),
        ),
        bottomNavigationBar: _BottomBar(
          index: _tab,
          onTab: (i) => setState(() {
            _tab = i;
            if (i == 2) _mushafOpened = true;
          }),
          onUpload: () => ProjectLauncher.chooseSource(context),
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTab;
  final VoidCallback onUpload;
  const _BottomBar({required this.index, required this.onTab, required this.onUpload});

  // مقاسات ثابتة كي يُحسب مكان الإطار الذهبي المنزلق بدقة.
  static const double _barH = 74, _iconW = 54, _iconH = 34, _gap = 3, _labelH = 17;
  static const double _plusW = 58 + 12;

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
            final slot = (w - _plusW) / 4;
            // ترتيب الخانات: [0][1][+][2][3]، والاتجاه من اللغة.
            final start = index < 2 ? index * slot : 2 * slot + _plusW + (index - 2) * slot;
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
                    item(1, Icons.video_library_outlined, Icons.video_library_rounded, context.tr('nav.projects')),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: RoundIconButton(
                        icon: Icons.add_rounded,
                        gold: true,
                        size: 58,
                        tooltip: context.tr('nav.newProject'),
                        onPressed: onUpload,
                      ),
                    ),
                    // زر + بالنص بالضبط: كبستين يمين وكبستين شمال (يوم 11).
                    item(2, Icons.menu_book_outlined, Icons.menu_book_rounded, context.tr('nav.mushaf')),
                    item(3, Icons.settings_outlined, Icons.settings_rounded, context.tr('nav.settings')),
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
  final VoidCallback onSeeAll;
  final VoidCallback? onOpenMushaf;
  const HomePage({super.key, required this.onSeeAll, this.onOpenMushaf});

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
        // يوم 13: عدّاد دقائق التصدير (مؤقت لحد يوم 16)، شريحة صغيرة.
        const SliverPadding(
          padding: EdgeInsets.fromLTRB(20, 12, 20, 0),
          sliver: SliverToBoxAdapter(child: Align(alignment: AlignmentDirectional.centerStart, child: MinutesChip())),
        ),
        // ── الصفحة الأولى: الخياران الكبيران ──
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          sliver: SliverToBoxAdapter(child: MushafFeatureCard(onOpen: onOpenMushaf)),
        ),
        const SliverPadding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
          sliver: SliverToBoxAdapter(child: AutoTranscribeCard()),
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

/// زر "النسخ التلقائي لآيات القرآن" تحت "مصحفي" (يوم 14، طلب أنس): يفتح صفحة
/// فيها تحميل ملف أو تصوير، ودقائق التصدير، والاشتراكات، والخطة المجانية.
///
/// نسخة الأصدقاء رقم 2: الخانة مقفلة بكود دخول (lib/access/auto_access.dart)
/// لحد ما يتحقق كود صحيح على هذا الجهاز؛ بعدها بتفتح مباشرة بدون كود كل مرة.
class AutoTranscribeCard extends StatelessWidget {
  const AutoTranscribeCard({super.key});

  static Future<void> open(BuildContext context) async {
    if (!AppSettings.autoUnlocked.value) {
      final unlocked = await showAccessCodeSheet(context);
      if (unlocked != true || !context.mounted) return;
    }
    if (!context.mounted) return;
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AutoTranscribeScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return ValueListenableBuilder<bool>(
      valueListenable: AppSettings.autoUnlocked,
      builder: (_, unlocked, __) => GlassCard(
        key: const ValueKey('home-auto-card'),
        padding: const EdgeInsets.fromLTRB(18, 18, 16, 18),
        borderColor: kAutoTeal.withValues(alpha: 0.6),
        onTap: () => open(context),
        child: Row(
          children: [
            const AutoEmblem(size: 76),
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
                      Text(context.tr('home.autoTitle'),
                          style: TextStyle(
                              fontFamily: kUiFont,
                              fontSize: 20,
                              height: 1.3,
                              fontWeight: FontWeight.w700,
                              color: p.text)),
                      if (!unlocked) AyahTag(context.tr('access.badge'), gold: false),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(context.tr('home.autoDesc'),
                      style: TextStyle(
                          fontFamily: kUiFont, fontSize: 13, height: 1.45, color: p.textMuted)),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Icon(unlocked ? Icons.chevron_right_rounded : Icons.lock_outline_rounded,
                color: p.accentText, size: unlocked ? 28 : 24),
          ],
        ),
      ),
    );
  }
}

/// لوحة سفلية لإدخال كود الدخول (lib/access/auto_access.dart).
/// بترجع true لو انفتح (كود صحيح)، وإلا null.
Future<bool?> showAccessCodeSheet(BuildContext context) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: const _AccessCodeSheet(),
    ),
  );
}

class _AccessCodeSheet extends StatefulWidget {
  const _AccessCodeSheet();

  @override
  State<_AccessCodeSheet> createState() => _AccessCodeSheetState();
}

class _AccessCodeSheetState extends State<_AccessCodeSheet> {
  final _controller = TextEditingController();
  String? _error;
  bool _checking = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_checking) return;
    final input = _controller.text;
    if (normalizeAccessCode(input).isEmpty) return;
    setState(() {
      _checking = true;
      _error = null;
    });
    final result = await redeemAccessCode(input, await AppSettings.deviceId());
    if (!mounted) return;
    if (result != AccessResult.ok) {
      HapticFeedback.heavyImpact();
      setState(() {
        _checking = false;
        _error = context.tr(switch (result) {
          AccessResult.used => 'access.used',
          AccessResult.network => 'access.network',
          _ => 'access.wrong',
        });
      });
      return;
    }
    await AppSettings.setAutoUnlocked(true);
    if (!mounted) return;
    Navigator.of(context).pop(true);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(context.tr('access.unlocked'))));
  }

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(context.tr('access.title'),
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontFamily: kUiFont, fontSize: 22, fontWeight: FontWeight.w700, color: p.text)),
            const SizedBox(height: 6),
            Text(context.tr('access.hint'),
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: kUiFont, fontSize: 13, height: 1.45, color: p.textMuted)),
            const SizedBox(height: 18),
            Directionality(
              textDirection: TextDirection.ltr,
              child: TextField(
                controller: _controller,
                autofocus: true,
                textAlign: TextAlign.center,
                textCapitalization: TextCapitalization.characters,
                inputFormatters: [UpperCaseTextFormatter()],
                textInputAction: TextInputAction.done,
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                onSubmitted: (_) => _submit(),
                style: TextStyle(
                    fontFamily: kUiFont,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.2,
                    color: p.text),
                decoration: InputDecoration(
                  hintText: context.tr('access.fieldLabel'),
                  errorText: _error,
                  prefixIcon: Icon(Icons.vpn_key_outlined, color: p.accentText),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
                ),
              ),
            ),
            const SizedBox(height: 18),
            GoldButton(
              label: context.tr('access.submit'),
              icon: Icons.check_rounded,
              onPressed: _checking ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}

/// يحوّل الإدخال لحروف كابيتال أثناء الكتابة (شكل الكود: حروف وأرقام فقط).
class UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    return newValue.copyWith(text: newValue.text.toUpperCase());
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

/// شعار "النسخ التلقائي": موجة صوت ذهبية تتحول إلى أسطر نص.
class AutoEmblem extends StatelessWidget {
  final double size;
  const AutoEmblem({super.key, required this.size});

  static const _levels = [0.35, 0.7, 1.0, 0.55, 0.85, 0.4, 0.65];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AyahColors.gold.withValues(alpha: 0.28), AyahColors.gold.withValues(alpha: 0.06)],
        ),
        border: Border.all(color: AyahColors.gold.withValues(alpha: 0.7), width: 1.4),
      ),
      padding: EdgeInsets.all(size * 0.16),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            WaveBars(levels: _levels, height: size * 0.3, color: AyahColors.gold),
            SizedBox(height: size * 0.08),
            for (final w in const [1.0, 0.7])
              Padding(
                padding: EdgeInsets.only(top: size * 0.05),
                child: FractionallySizedBox(
                  widthFactor: w,
                  child: Container(
                    height: size * 0.06,
                    decoration: BoxDecoration(
                      color: AyahColors.gold.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(4),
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

/// قائمة المشاريع (بتسمع لـ [AppSettings.projectsRevision]).
class _RecentList extends StatefulWidget {
  final int? limit;
  const _RecentList({this.limit});

  @override
  State<_RecentList> createState() => _RecentListState();
}

class _RecentListState extends State<_RecentList> {
  List<RecentProject>? _items;

  @override
  void initState() {
    super.initState();
    AppSettings.projectsRevision.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    AppSettings.projectsRevision.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    List<RecentProject> all;
    try {
      final store = await AppSettings.projects();
      all = await store.list();
    } catch (_) {
      all = const [];
    }
    if (mounted) setState(() => _items = all);
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    if (items == null) {
      return const SliverToBoxAdapter(
        child: Padding(padding: EdgeInsets.all(30), child: Center(child: GoldLoader())),
      );
    }
    if (items.isEmpty) {
      return const SliverPadding(
        padding: EdgeInsets.symmetric(horizontal: 20),
        sliver: SliverToBoxAdapter(child: _EmptyProjects()),
      );
    }
    final shown = widget.limit == null ? items : items.take(widget.limit!).toList();
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      sliver: SliverList.separated(
        itemCount: shown.length,
        separatorBuilder: (_, __) => const SizedBox(height: 14),
        itemBuilder: (_, i) => ProjectCard(project: shown[i], highlight: i == 0),
      ),
    );
  }
}

class _EmptyProjects extends StatelessWidget {
  const _EmptyProjects();

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return GlassCard(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
      child: Column(
        children: [
          Opacity(
            opacity: 0.55,
            child: Image.asset('assets/branding/logo_wave.png', height: 46),
          ),
          const SizedBox(height: 14),
          Text(context.tr('home.noProjects'),
              style: TextStyle(
                  fontFamily: kUiFont, fontSize: 17, fontWeight: FontWeight.w700, color: p.text)),
          const SizedBox(height: 6),
          Text(context.tr('home.noProjectsHint'),
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: kUiFont, fontSize: 13, color: p.textMuted)),
        ],
      ),
    );
  }
}

/// بطاقة مشروع: اسم السورة، الآيات، موجة، زر تشغيل، ووسوم.
class ProjectCard extends StatelessWidget {
  final RecentProject project;
  final bool highlight;
  const ProjectCard({super.key, required this.project, this.highlight = false});

  String _ago(BuildContext context, DateTime t) {
    final d = DateTime.now().difference(t);
    final st = context.strings;
    if (d.inMinutes < 1) return st.t('time.now');
    if (d.inHours < 1) return st.t('time.minutes', {'n': d.inMinutes});
    if (d.inDays < 1) return st.t('time.hours', {'n': d.inHours});
    if (d.inDays < 30) return st.t('time.days', {'n': d.inDays});
    return st.digits('${t.year}/${t.month}/${t.day}');
  }

  String _dur(BuildContext context, double s) {
    final t = s.round();
    return context.strings.digits('${t ~/ 60}:${(t % 60).toString().padLeft(2, '0')}');
  }

  Future<void> _menu(BuildContext context) async {
    final ok = await showAyahDialog<bool>(
      context,
      (ctx) => AlertDialog(
        title: Text(ctx.tr('project.removeTitle')),
        content: Text(ctx.tr('project.removeBody')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.tr('common.cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(ctx.tr('common.remove'))),
        ],
      ),
    );
    if (ok != true) return;
    final store = await AppSettings.projects();
    await store.remove(project.id);
    AppSettings.projectsChanged();
  }

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final wave = project.wave.isEmpty ? List<double>.filled(40, 0.3) : project.wave;
    final st = context.strings;
    SurahNames.instance.ensureLoaded();
    final names = localizedProjectTitle(
        project, (n) => SurahNames.instance.name(n, st.lang), st);
    final arabicTitle = st.lang == AppLang.ar || project.surahs.isEmpty;
    return GlassCard(
      highlight: highlight,
      padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
      onTap: () => ProjectLauncher.openRecent(context, project),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FitText(names.title,
                    style: TextStyle(
                        fontFamily: arabicTitle ? 'Amiri' : kUiFont,
                        fontSize: arabicTitle ? 24 : 20,
                        height: 1.4,
                        fontWeight: FontWeight.w700,
                        color: p.text)),
                FitText('${names.subtitle}  •  ${_dur(context, project.durationSeconds)}  •  ${_ago(context, project.updatedAt)}',
                    style: TextStyle(fontFamily: kUiFont, fontSize: 12, color: p.textMuted)),
                const SizedBox(height: 10),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: WaveBars(
                    levels: wave,
                    height: 38,
                    color: highlight ? AyahColors.gold : p.accent.withValues(alpha: 0.75),
                  ),
                ),
                const SizedBox(height: 10),
                Row(children: [
                  AyahTag(context.tr('tag.ayahs')),
                  const SizedBox(width: 8),
                  AyahTag(context.tr('tag.tafsir'), gold: false),
                ]),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkResponse(
                onTap: () => _menu(context),
                radius: 22,
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: p.dark ? const Color(0x22FFFFFF) : const Color(0x11000000),
                  ),
                  child: Icon(Icons.delete_outline_rounded, size: 20, color: p.textMuted),
                ),
              ),
              const SizedBox(height: 22),
              RoundIconButton(
                icon: Icons.play_arrow_rounded,
                gold: true,
                size: 52,
                tooltip: context.tr('project.open'),
                onPressed: () => ProjectLauncher.openRecent(context, project),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// كل المشاريع.
class ProjectsPage extends StatelessWidget {
  const ProjectsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 6),
          sliver: SliverToBoxAdapter(
            child: Text(context.tr('nav.projects'),
                style: TextStyle(
                    fontFamily: kUiFont, fontSize: 28, fontWeight: FontWeight.w700, color: p.text)),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
          sliver: SliverToBoxAdapter(
            child: Text(context.tr('projects.hint'),
                style: TextStyle(fontFamily: kUiFont, fontSize: 13, color: p.textMuted)),
          ),
        ),
        const _RecentList(),
        const SliverToBoxAdapter(child: SizedBox(height: 120)),
      ],
    );
  }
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


/// يوم 13: شريحة دقائق التصدير بالرئيسية (القسم 14.7: خانة تفاعلية). يوم 14: تكتب
/// المستخدم من الحد بوحداته ("١٨ ثانية من ٢٠ دقيقة")، والكبسة تفتح صفحة النسخ التلقائي.
/// عرض فقط: لا تمنح دقائق ولا تمنع تصديرًا.
class MinutesChip extends StatefulWidget {
  const MinutesChip({super.key});

  @override
  State<MinutesChip> createState() => _MinutesChipState();
}

class _MinutesChipState extends State<MinutesChip> {
  ExportMinutesStore? _store;

  @override
  void initState() {
    super.initState();
    AppSettings.minutes().then((s) {
      if (mounted) setState(() => _store = s);
    }).catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final st = _store;
    Widget chip(ExportMinutes? m) {
      final secs = m == null ? 0.0 : m.at(DateTime.now()).seconds;
      final used = formatDuration(context.strings, secs);
      final total = formatDuration(context.strings, kFreeMinutes * 60.0);
      return Material(
        color: AyahColors.gold.withValues(alpha: 0.12),
        shape: StadiumBorder(side: BorderSide(color: AyahColors.gold.withValues(alpha: 0.55))),
        child: InkWell(
          key: const ValueKey('home-minutes-chip'),
          customBorder: const StadiumBorder(),
          onTap: () => AutoTranscribeCard.open(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.timer_outlined, size: 18, color: p.accentText),
              const SizedBox(width: 6),
              Flexible(
                child: FitText(context.tr('minutes.chip', {'u': used, 't': total}),
                    style: TextStyle(fontFamily: kUiFont, fontSize: 13, fontWeight: FontWeight.w600, color: p.text)),
              ),
            ]),
          ),
        ),
      );
    }

    if (st == null) return chip(null);
    return ValueListenableBuilder<ExportMinutes>(valueListenable: st.value, builder: (_, m, __) => chip(m));
  }
}
