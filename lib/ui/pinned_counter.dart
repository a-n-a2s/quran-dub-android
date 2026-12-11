// عدّاد التقدّم الثابت فوق القائمة (أذكار الصباح والمساء، يوم 12؛ والأدعية، يوم 14
// بطلب أنس): يظهر بلون فيروزي غامق شفاف لما تنزل، ويلحقك، وينبض مع كل ضغطة.
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import 'app_theme.dart';

/// العدّاد الثابت بمكانه فوق القائمة: ينزلق من فوق لما [pinned] تصير true.
class PinnedProgressOverlay extends StatelessWidget {
  final ValueListenable<bool> pinned;
  final int done;
  final int total;
  final int taps;
  const PinnedProgressOverlay(
      {super.key, required this.pinned, required this.done, required this.total, required this.taps});

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 6,
      left: 16,
      right: 16,
      child: ValueListenableBuilder<bool>(
        valueListenable: pinned,
        builder: (context, on, _) => IgnorePointer(
          ignoring: !on,
          child: AnimatedSlide(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutBack,
            offset: on ? Offset.zero : const Offset(0, -1.6),
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: on ? 1 : 0,
              child: PinnedProgressCounter(
                key: const ValueKey('pinned-progress'),
                done: done,
                total: total,
                taps: taps,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// عدّاد ثابت شفاف بلون مختلف يظهر عند النزول، ويَنبض مع كل ضغطة.
class PinnedProgressCounter extends StatelessWidget {
  final int done;
  final int total;
  final int taps;
  const PinnedProgressCounter({super.key, required this.done, required this.total, required this.taps});

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    const tint = Color(0xFF2BB5A0); // فيروزي شفاف يتميّز عن ذهبي البطاقة
    final r = BorderRadius.circular(22);
    return TweenAnimationBuilder<double>(
      key: ValueKey(taps),
      tween: Tween(begin: 1, end: 0),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Transform.scale(
        scale: 1 + 0.06 * t,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: r,
            boxShadow: [
              BoxShadow(color: tint.withValues(alpha: 0.18 + 0.4 * t), blurRadius: 14 + 16 * t, spreadRadius: 2 * t),
            ],
          ),
          child: child,
        ),
      ),
      child: ClipRRect(
        borderRadius: r,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: r,
              color: tint.withValues(alpha: p.dark ? 0.22 : 0.20),
              border: Border.all(color: tint.withValues(alpha: 0.55)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr('adhkar.progress', {'done': done, 'total': total}),
                    style: TextStyle(fontFamily: kUiFont, fontWeight: FontWeight.w700, color: p.text)),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: total == 0 ? 0 : done / total),
                    duration: const Duration(milliseconds: 350),
                    curve: Curves.easeOutCubic,
                    builder: (context, v, _) => LinearProgressIndicator(
                      value: v,
                      minHeight: 6,
                      color: tint,
                      backgroundColor: p.cardBorder.withValues(alpha: 0.3),
                    ),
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
