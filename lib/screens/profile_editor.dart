// تعديل الاسم والعمر من الإعدادات (يوم 11). نفس حقل الاسم ومسطرة العمر تبع
// شاشة التسجيل، بلوحة سفلية.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../profile/user_profile.dart';
import '../ui/app_settings.dart';
import '../ui/app_theme.dart';
import '../ui/ayah_widgets.dart';
import 'onboarding_screen.dart';
import '../l10n/strings.dart';

Future<void> showProfileEditor(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    // دخول أبطأ قليلًا وخروج أسرع، ليُرى تتابع العناصر.
    sheetAnimationStyle: const AnimationStyle(
      duration: Duration(milliseconds: 650),
      reverseDuration: Duration(milliseconds: 380),
    ),
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: const ProfileEditorPanel(),
    ),
  );
}

/// يُظهر عنصرًا بتتابع مع لفّة ثلاثية الأبعاد خفيفة، مربوطًا بحركة فتح اللوحة؛
/// وعند الإغلاق تعمل الحركة بالعكس فيخرج كل عنصر بلفّة مماثلة.
class _Reveal extends StatelessWidget {
  final int index;
  final Widget child;
  const _Reveal({required this.index, required this.child});

  @override
  Widget build(BuildContext context) {
    final anim = ModalRoute.of(context)?.animation ?? kAlwaysCompleteAnimation;
    final begin = (index * 0.1).clamp(0.0, 0.5);
    final curve = Interval(begin, (begin + 0.5).clamp(0.0, 1.0), curve: Curves.easeOutCubic);
    return AnimatedBuilder(
      animation: anim,
      child: child,
      builder: (context, child) {
        final t = curve.transform(anim.value);
        final sign = index.isEven ? 1.0 : -1.0; // يمينًا ويسارًا بالتناوب
        final m = Matrix4.identity()
          ..setEntry(3, 2, 0.001)
          ..translate(0.0, (1 - t) * 34.0)
          ..rotateX((1 - t) * 0.6)
          ..rotateZ((1 - t) * 0.14 * sign);
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform(alignment: Alignment.center, transform: m, child: child),
        );
      },
    );
  }
}

class ProfileEditorPanel extends StatefulWidget {
  const ProfileEditorPanel({super.key});

  @override
  State<ProfileEditorPanel> createState() => _ProfileEditorPanelState();
}

class _ProfileEditorPanelState extends State<ProfileEditorPanel> {
  late final UserProfile? _old = AppSettings.profile.value;
  late final _name = TextEditingController(text: _old?.name ?? '');
  late int _age = _old?.age ?? kDefaultAge;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final err = validateName(_name.text);
    if (err != null) {
      HapticFeedback.heavyImpact();
      setState(() => _error = err);
      return;
    }
    final old = _old;
    final p = old == null
        ? UserProfile.create(name: _name.text, age: _age)
        : old.copyWith(name: _name.text, age: _age);
    await AppSettings.saveProfile(p);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Reveal(
              index: 0,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: IconButton(
                  tooltip: context.tr('common.close'),
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 30),
                ),
              ),
            ),
            _Reveal(
              index: 1,
              child: Text(context.tr('settings.profile'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: kUiFont, fontSize: 22, fontWeight: FontWeight.w700, color: p.text)),
            ),
            const SizedBox(height: 4),
            _Reveal(
              index: 2,
              child: Text(context.tr('profile.local'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: kUiFont, fontSize: 12.5, color: p.textMuted)),
            ),
            const SizedBox(height: 18),
            _Reveal(
              index: 3,
              child: NameField(
                controller: _name,
                error: _error,
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
              ),
            ),
            const SizedBox(height: 14),
            _Reveal(
              index: 4,
              child: AgeInput(age: _age, onChanged: (v) => setState(() => _age = v)),
            ),
            const SizedBox(height: 18),
            _Reveal(
              index: 5,
              child: GoldButton(label: context.tr('common.save'), icon: Icons.check_rounded, onPressed: _save),
            ),
          ],
        ),
      ),
    );
  }
}
