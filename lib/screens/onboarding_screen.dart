// شاشة الترحيب والتسجيل (يوم 11، طلب أنس: "قبل كل اشي"). بتطلع **أول فتح بس**:
// ترحيب فخم بهوية التطبيق (الشعار متحرك وتفاعلي: أعمدة ذهبية بتتحرك بسلاسة وبتستجيب
// للمس، بدون إطار دائري، على خلفية زمردية)،
// بعدين الاسم، بعدين العمر (مسطرة بتنسحب أو كتابة الرقم). البيانات محلية بس
// (`AppSettings.saveProfile`)، وما بتنبعت لأي مكان.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../profile/user_profile.dart';
import '../projects/recent_projects.dart' show toArabicDigits;
import '../ui/age_ruler.dart';
import '../ui/animated_logo.dart';
import '../ui/app_settings.dart';
import '../ui/app_theme.dart';
import '../ui/ayah_widgets.dart';
import '../l10n/strings.dart';
import '../ui/language_picker.dart';

class OnboardingScreen extends StatefulWidget {
  /// للاختبارات (اللقطات): يبلّش من خطوة معيّنة.
  final int initialStep;

  /// بيتنادى بعد الحفظ (الافتراضي: `AppSettings.saveProfile` بيبدّل الشاشة).
  final ValueChanged<UserProfile>? onDone;

  /// حركة زر اللغة الدائمة (تُطفأ باللقطات فقط).
  final bool animateLanguageButton;

  const OnboardingScreen(
      {super.key, this.initialStep = 0, this.onDone, this.animateLanguageButton = true});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> with TickerProviderStateMixin {
  late final PageController _pages = PageController(initialPage: widget.initialStep);
  late int _step = widget.initialStep;
  final _name = TextEditingController();
  final _nameFocus = FocusNode();
  String? _nameError;
  int _age = kDefaultAge;
  bool _saving = false;

  @override
  void dispose() {
    _pages.dispose();
    _name.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  void _go(int step) {
    FocusScope.of(context).unfocus();
    setState(() => _step = step);
    _pages.animateToPage(step,
        duration: const Duration(milliseconds: 520), curve: Curves.easeOutCubic);
    if (step == 1) {
      Future<void>.delayed(const Duration(milliseconds: 560), () {
        if (mounted && _step == 1) _nameFocus.requestFocus();
      });
    }
  }

  void _nextFromName() {
    final err = validateName(_name.text);
    setState(() => _nameError = err);
    if (err != null) {
      HapticFeedback.heavyImpact();
      return;
    }
    HapticFeedback.lightImpact();
    _go(2);
  }

  Future<void> _finish() async {
    if (_saving) return;
    final nameErr = validateName(_name.text);
    if (nameErr != null) {
      setState(() => _nameError = nameErr);
      _go(1);
      return;
    }
    if (validateAge(_age) != null) return;
    setState(() => _saving = true);
    HapticFeedback.mediumImpact();
    final profile = UserProfile.create(name: _name.text, age: _age);
    final done = widget.onDone;
    if (done != null) {
      done(profile);
    } else {
      await AppSettings.saveProfile(profile);
    }
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: p.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        body: AyahBackground(
          child: SafeArea(
            child: Column(
              children: [
                SizedBox(
                  height: 56,
                  child: Stack(
                    children: [
                      AnimatedOpacity(
                        opacity: _step == 0 ? 0 : 1,
                        duration: const Duration(milliseconds: 250),
                        child: IgnorePointer(
                          ignoring: _step == 0,
                          child: Row(
                            children: [
                              const SizedBox(width: 8),
                              IconButton(
                                tooltip: context.tr('onb.back'),
                                onPressed: _step == 0 ? null : () => _go(_step - 1),
                                // أيقونات الأسهم تنقلب تلقائيًا مع اتجاه اللغة.
                                icon: Icon(Icons.arrow_back_rounded, color: p.text),
                              ),
                              const Spacer(),
                              _Dots(count: 2, index: math.max(0, _step - 1)),
                              const Spacer(),
                              const SizedBox(width: 56),
                            ],
                          ),
                        ),
                      ),
                      // كبسة "Language" (يوم 12، طلب أنس): بأعلى شاشة الترحيب.
                      PositionedDirectional(
                        top: 6,
                        end: 14,
                        child: AnimatedSlide(
                          offset: _step == 0 ? Offset.zero : const Offset(0, -1.4),
                          duration: const Duration(milliseconds: 320),
                          curve: Curves.easeOutCubic,
                          child: AnimatedOpacity(
                            opacity: _step == 0 ? 1 : 0,
                            duration: const Duration(milliseconds: 250),
                            child: IgnorePointer(
                              ignoring: _step != 0,
                              child: LanguageButton(animate: widget.animateLanguageButton),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: PageView(
                    controller: _pages,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      _WelcomeStep(onStart: () => _go(1)),
                      _NameStep(
                        controller: _name,
                        focus: _nameFocus,
                        error: _nameError,
                        onChanged: (_) {
                          if (_nameError != null) setState(() => _nameError = null);
                        },
                        onNext: _nextFromName,
                      ),
                      _AgeStep(
                        name: cleanName(_name.text),
                        age: _age,
                        onAge: (v) => setState(() => _age = v),
                        saving: _saving,
                        onDone: _finish,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  final int count;
  final int index;
  const _Dots({required this.count, required this.index});

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            margin: const EdgeInsets.symmetric(horizontal: 4),
            width: i == index ? 28 : 8,
            height: 8,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              gradient: i <= index ? AyahColors.goldGradient : null,
              color: i <= index ? null : p.textMuted.withValues(alpha: 0.35),
            ),
          ),
      ],
    );
  }
}

/// الخطوة 1: الترحيب.
class _WelcomeStep extends StatefulWidget {
  final VoidCallback onStart;
  const _WelcomeStep({required this.onStart});

  @override
  State<_WelcomeStep> createState() => _WelcomeStepState();
}

class _WelcomeStepState extends State<_WelcomeStep> with TickerProviderStateMixin {
  // دخول (مرة وحدة). حركة الشعار نفسها جوا `AnimatedAyahLogo`.
  late final AnimationController _intro =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..forward();

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  Animation<double> _part(double a, double b) =>
      CurvedAnimation(parent: _intro, curve: Interval(a, b, curve: Curves.easeOutCubic));

  Widget _reveal(double a, double b, Widget child) {
    final t = _part(a, b);
    return AnimatedBuilder(
      animation: t,
      builder: (_, c) => Opacity(
        opacity: t.value,
        child: Transform.translate(offset: Offset(0, 24 * (1 - t.value)), child: c),
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        // الشعار أعرض من طوله (الارتفاع نحو 79% من العرض)، فنحسب العرض من ارتفاع المتاح.
        final logo = math.min(box.maxWidth - 40, math.min(330.0, box.maxHeight * 0.40));
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(26, 0, 26, 24),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight - 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedAyahLogo(width: logo),
                const SizedBox(height: 26),
                _reveal(
                  0.3,
                  0.75,
                  Column(children: [
                    Text(context.tr('onb.welcome'),
                        style: TextStyle(
                            fontFamily: kUiFont, fontSize: 16, color: p.accentText, letterSpacing: 0.5)),
                    const SizedBox(height: 6),
                    ShaderMask(
                      shaderCallback: (r) => AyahColors.goldVertical.createShader(r),
                      child: Text(context.tr('app.name'),
                          style: const TextStyle(
                              fontFamily: kUiFont,
                              fontSize: 38,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              height: 1.25)),
                    ),
                    const SizedBox(height: 10),
                    Text(context.tr('onb.intro'),
                        textAlign: TextAlign.center,
                        style: TextStyle(fontFamily: kUiFont, fontSize: 15, height: 1.6, color: p.textMuted)),
                  ]),
                ),
                const SizedBox(height: 26),
                _reveal(0.45, 0.9, _Feature(Icons.graphic_eq_rounded, context.tr('onb.f1'), context.tr('onb.f1s'))),
                const SizedBox(height: 10),
                _reveal(0.52, 0.95, _Feature(Icons.subject_rounded, context.tr('onb.f2'), context.tr('onb.f2s'))),
                const SizedBox(height: 10),
                _reveal(0.6, 1, _Feature(Icons.menu_book_rounded, context.tr('nav.mushaf'), context.tr('onb.f3s'))),
                const SizedBox(height: 30),
                _reveal(
                  0.7,
                  1,
                  GoldButton(
                    label: context.tr('onb.start'),
                    icon: Icons.arrow_forward_rounded,
                    height: 58,
                    fontSize: 19,
                    onPressed: widget.onStart,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Feature extends StatelessWidget {
  final IconData icon;
  final String title;
  final String sub;
  const _Feature(this.icon, this.title, this.sub);

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return GlassCard(
      radius: 20,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AyahColors.gold.withValues(alpha: 0.14),
              border: Border.all(color: AyahColors.gold.withValues(alpha: 0.4)),
            ),
            child: Icon(icon, color: AyahColors.gold, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        fontFamily: kUiFont, fontSize: 15, fontWeight: FontWeight.w600, color: p.text)),
                Text(sub, style: TextStyle(fontFamily: kUiFont, fontSize: 12.5, color: p.textMuted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StepHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final String sub;
  const _StepHeader({required this.icon, required this.title, required this.sub});

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return Column(
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: AyahColors.goldGradient,
            boxShadow: [BoxShadow(color: AyahColors.gold.withValues(alpha: 0.4), blurRadius: 24)],
          ),
          child: Icon(icon, size: 36, color: AyahColors.deep),
        ),
        const SizedBox(height: 18),
        Text(title,
            textAlign: TextAlign.center,
            style: TextStyle(fontFamily: kUiFont, fontSize: 28, fontWeight: FontWeight.w700, color: p.text)),
        const SizedBox(height: 8),
        Text(sub,
            textAlign: TextAlign.center,
            style: TextStyle(fontFamily: kUiFont, fontSize: 14, height: 1.6, color: p.textMuted)),
      ],
    );
  }
}

/// الخطوة 2: الاسم.
class _NameStep extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focus;
  final String? error;
  final ValueChanged<String> onChanged;
  final VoidCallback onNext;
  const _NameStep({
    required this.controller,
    required this.focus,
    required this.error,
    required this.onChanged,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(26, 24, 26, 24),
      child: Column(
        children: [
          _StepHeader(
            icon: Icons.person_rounded,
            title: context.tr('onb.nameTitle'),
            sub: context.tr('onb.nameSub'),
          ),
          const SizedBox(height: 30),
          NameField(controller: controller, focus: focus, error: error, onChanged: onChanged, onSubmitted: onNext),
          const SizedBox(height: 28),
          GoldButton(label: context.tr('onb.next'), icon: Icons.arrow_forward_rounded, height: 56, onPressed: onNext),
        ],
      ),
    );
  }
}

/// حقل الاسم (مشترك مع تعديل الملف بالإعدادات).
class NameField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode? focus;
  final String? error;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onSubmitted;
  const NameField({
    super.key,
    required this.controller,
    this.focus,
    this.error,
    this.onChanged,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return TextField(
      controller: controller,
      focusNode: focus,
      textAlign: TextAlign.center,
      textCapitalization: TextCapitalization.words,
      textInputAction: TextInputAction.next,
      maxLength: kMaxNameLength,
      onChanged: onChanged,
      onSubmitted: (_) => onSubmitted?.call(),
      style: TextStyle(fontFamily: kUiFont, fontSize: 22, fontWeight: FontWeight.w600, color: p.text),
      decoration: InputDecoration(
        hintText: context.tr('onb.nameHint'),
        counterText: '',
        errorText: error,
        prefixIcon: Icon(Icons.badge_outlined, color: p.accentText),
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
      ),
    );
  }
}

/// الخطوة 3: العمر.
class _AgeStep extends StatelessWidget {
  final String name;
  final int age;
  final ValueChanged<int> onAge;
  final bool saving;
  final VoidCallback onDone;
  const _AgeStep({
    required this.name,
    required this.age,
    required this.onAge,
    required this.saving,
    required this.onDone,
  });

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 24),
      child: Column(
        children: [
          _StepHeader(
            icon: Icons.cake_rounded,
            title: name.isEmpty
                ? context.tr('onb.ageTitle')
                : context.tr('onb.ageTitleName', {'name': name}),
            sub: context.tr('onb.ageSub'),
          ),
          const SizedBox(height: 22),
          AgeInput(age: age, onChanged: onAge),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.lock_outline_rounded, size: 16, color: p.textMuted),
              const SizedBox(width: 6),
              Flexible(
                child: Text(context.tr('onb.privacy'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontFamily: kUiFont, fontSize: 12, color: p.textMuted)),
              ),
            ],
          ),
          const SizedBox(height: 26),
          GoldButton(
            label: saving ? context.tr('onb.wait') : context.tr('onb.finish'),
            icon: Icons.check_rounded,
            height: 56,
            onPressed: saving ? null : onDone,
          ),
        ],
      ),
    );
  }
}

/// الرقم الكبير + المسطرة + "اكتب الرقم" (مشترك مع الإعدادات).
class AgeInput extends StatefulWidget {
  final int age;
  final ValueChanged<int> onChanged;
  const AgeInput({super.key, required this.age, required this.onChanged});

  @override
  State<AgeInput> createState() => _AgeInputState();
}

class _AgeInputState extends State<AgeInput> {
  bool _typing = false;
  final _text = TextEditingController();
  final _focus = FocusNode();
  String? _error;

  /// الرقم المعروض أثناء سحب المسطرة. يتغيّر بلا إعادة بناء الشاشة كلها، والقيمة
  /// تُحفظ عند الأب مرة واحدة حين تستقر المسطرة.
  late final ValueNotifier<int> _live = ValueNotifier(widget.age);

  @override
  void didUpdateWidget(covariant AgeInput old) {
    super.didUpdateWidget(old);
    if (widget.age != old.age) _live.value = widget.age;
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    _live.dispose();
    super.dispose();
  }

  void _startTyping() {
    HapticFeedback.selectionClick();
    setState(() {
      _typing = true;
      _error = null;
      _text.text = '${_live.value}';
      _text.selection = TextSelection(baseOffset: 0, extentOffset: _text.text.length);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
  }

  void _commit() {
    final v = parseAgeInput(_text.text);
    final err = v == null ? context.tr('onb.typeNumber') : validateAge(v);
    if (err != null) {
      HapticFeedback.heavyImpact();
      setState(() => _error = err);
      return;
    }
    widget.onChanged(v!);
    setState(() => _typing = false);
    _focus.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final readout = GestureDetector(
      onTap: _startTyping,
      behavior: HitTestBehavior.opaque,
      child: Column(
        children: [
          // الرقم الكبير بتدرّج ذهبي من فرشاة النص نفسه (بلا طبقة ShaderMask تُعاد
          // بكل رقم)، ويتغيّر وحده أثناء السحب.
          ValueListenableBuilder<int>(
            valueListenable: _live,
            builder: (_, age, __) => AnimatedSwitcher(
              duration: const Duration(milliseconds: 120),
              transitionBuilder: (c, a) => FadeTransition(
                opacity: a,
                child: ScaleTransition(scale: Tween(begin: 0.92, end: 1.0).animate(a), child: c),
              ),
              child: Text(
                toArabicDigits('$age'),
                key: ValueKey(age),
                style: TextStyle(
                  fontFamily: kUiFont,
                  fontSize: 76,
                  fontWeight: FontWeight.w700,
                  height: 1.1,
                  foreground: Paint()..shader = AyahColors.goldVertical.createShader(const Rect.fromLTWH(0, 0, 1, 84)),
                ),
              ),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(context.tr('onb.years'), style: TextStyle(fontFamily: kUiFont, fontSize: 16, color: p.accentText)),
              const SizedBox(width: 8),
              Icon(Icons.edit_rounded, size: 15, color: p.textMuted),
            ],
          ),
        ],
      ),
    );
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(8, 18, 8, 14),
      child: Column(
        children: [
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 220),
            crossFadeState: _typing ? CrossFadeState.showSecond : CrossFadeState.showFirst,
            firstChild: Center(child: readout),
            secondChild: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _text,
                      focusNode: _focus,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      maxLength: 3,
                      onSubmitted: (_) => _commit(),
                      style: TextStyle(
                          fontFamily: kUiFont, fontSize: 34, fontWeight: FontWeight.w700, color: p.text),
                      decoration: InputDecoration(
                        counterText: '',
                        errorText: _error,
                        hintText: '$kMinAge–$kMaxAge',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  RoundIconButton(icon: Icons.check_rounded, gold: true, size: 50, tooltip: context.tr('onb.ok'), onPressed: _commit),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          AgeRulerPicker(
            min: kMinAge,
            max: kMaxAge,
            value: widget.age,
            onChanged: (v) {
              _live.value = v;
              if (_typing) setState(() => _typing = false);
            },
            onSettled: (v) {
              if (v != widget.age) widget.onChanged(v);
            },
          ),
          const SizedBox(height: 4),
          TextButton.icon(
            onPressed: _typing ? _commit : _startTyping,
            icon: Icon(_typing ? Icons.straighten_rounded : Icons.keyboard_rounded, size: 18),
            label: Text(_typing ? context.tr('onb.backToRuler') : context.tr('onb.orType')),
          ),
        ],
      ),
    );
  }
}
