// اختيار العمر بمسطرة بتنسحب (يوم 11): زي تطبيقات الصحة الحديثة (مسطرة أفقية
// بتلتصق بالرقم بالنص، وهزّة خفيفة مع كل رقم، والرقم الكبير فوق). ذهبي على
// زمردي بهوية التطبيق.
//
// مبني على ListWheelScrollView مدوّر (مسطح: قطر كبير جداً)، فالالتصاق بالرقم
// (FixedExtentScrollPhysics) والرمية وتغيير الرقم جاهزين وسلسين، وبيرسم بس
// الشرطات الظاهرة.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_theme.dart';
import '../l10n/strings.dart';

/// مسطرة أرقام أفقية. الأرقام بتكبر لليمين دايماً (حتى بالواجهة العربية، زي
/// المسطرة الحقيقية).
class AgeRulerPicker extends StatefulWidget {
  final int min;
  final int max;
  final int value;
  final ValueChanged<int> onChanged;

  /// المسافة بين شرطتين (بكسل منطقي).
  final double spacing;
  final double height;

  const AgeRulerPicker({
    super.key,
    required this.min,
    required this.max,
    required this.value,
    required this.onChanged,
    this.spacing = 16,
    this.height = 96,
  }) : assert(max > min);

  @override
  State<AgeRulerPicker> createState() => _AgeRulerPickerState();
}

class _AgeRulerPickerState extends State<AgeRulerPicker> {
  late final FixedExtentScrollController _c;
  late final ValueNotifier<int> _current;

  int _clamp(int v) => v.clamp(widget.min, widget.max);

  @override
  void initState() {
    super.initState();
    _current = ValueNotifier<int>(_clamp(widget.value));
    _c = FixedExtentScrollController(initialItem: _current.value - widget.min);
  }

  @override
  void didUpdateWidget(covariant AgeRulerPicker old) {
    super.didUpdateWidget(old);
    final v = _clamp(widget.value);
    if (v != _current.value) {
      // تغيّر من برا (المستخدم كتب الرقم): المسطرة بتروح له بنعومة.
      _current.value = v;
      if (_c.hasClients) {
        _c.animateToItem(v - widget.min,
            duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic);
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    _current.dispose();
    super.dispose();
  }

  void _onItem(int i) {
    final v = widget.min + i;
    if (v == _current.value) return;
    _current.value = v;
    HapticFeedback.selectionClick();
    widget.onChanged(v);
  }

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final count = widget.max - widget.min + 1;
    final wheel = RotatedBox(
      quarterTurns: -1,
      child: ListWheelScrollView.useDelegate(
        controller: _c,
        itemExtent: widget.spacing,
        physics: const FixedExtentScrollPhysics(),
        // مسطح تقريباً (بدون انحناء العجلة).
        diameterRatio: 400,
        perspective: 0.0001,
        squeeze: 1,
        onSelectedItemChanged: _onItem,
        childDelegate: ListWheelChildBuilderDelegate(
          childCount: count,
          builder: (_, i) => RotatedBox(
            quarterTurns: 1,
            child: _Tick(
              value: widget.min + i,
              current: _current,
              muted: p.textMuted,
              text: p.text,
              height: widget.height,
            ),
          ),
        ),
      ),
    );
    return Semantics(
      label: context.tr('onb.ageLabel'),
      value: '${_current.value}',
      child: SizedBox(
        height: widget.height,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // الأطراف بتتلاشى.
              ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (r) => const LinearGradient(
                  colors: [Color(0x00FFFFFF), Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0x00FFFFFF)],
                  stops: [0, 0.22, 0.78, 1],
                ).createShader(r),
                child: wheel,
              ),
              // مؤشر النص الذهبي.
              IgnorePointer(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    width: 4,
                    height: widget.height * 0.62,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(3),
                      gradient: AyahColors.goldVertical,
                      boxShadow: [
                        BoxShadow(color: AyahColors.gold.withValues(alpha: 0.55), blurRadius: 12),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tick extends StatelessWidget {
  final int value;
  final ValueNotifier<int> current;
  final Color muted;
  final Color text;
  final double height;
  const _Tick({
    required this.value,
    required this.current,
    required this.muted,
    required this.text,
    required this.height,
  });

  @override
  Widget build(BuildContext context) {
    final major = value % 10 == 0;
    final mid = !major && value % 5 == 0;
    final h = major ? height * 0.46 : (mid ? height * 0.34 : height * 0.22);
    return ValueListenableBuilder<int>(
      valueListenable: current,
      builder: (_, cur, __) {
        final d = (cur - value).abs();
        final near = d == 0;
        final color = near
            ? AyahColors.gold
            : (d <= 2 ? text.withValues(alpha: 0.75) : muted.withValues(alpha: 0.6));
        return Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.bottomCenter,
          children: [
            Positioned(
              bottom: 0,
              child: Container(
                width: major ? 2.4 : 1.6,
                height: h,
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            if (major)
              Positioned(
                bottom: h + 6,
                child: SizedBox(
                  width: 48,
                  child: Text(
                    '$value',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: kUiFont,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
