// شريط القص (يوم 11، أدوات الفيديو): صور مصغّرة من الفيديو بعرض الشريط كامل،
// ومقبضين ذهبيين بطرفيه (زي CapCut)، والجزء برا القص معتّم. السحب بيعدّل بداية
// أو نهاية القص (القيم من [dragTrimHandle] الصافية).
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../export/video_tools.dart';
import '../../ui/app_theme.dart';

class TrimBar extends StatefulWidget {
  final double duration;
  final double start;
  final double end;
  final List<ui.Image?> thumbs;
  final void Function(double start, double end, bool isStart) onChanged;
  final VoidCallback? onDragEnd;
  final double height;

  const TrimBar({
    super.key,
    required this.duration,
    required this.start,
    required this.end,
    required this.thumbs,
    required this.onChanged,
    this.onDragEnd,
    this.height = 64,
  });

  @override
  State<TrimBar> createState() => _TrimBarState();
}

class _TrimBarState extends State<TrimBar> {
  static const double _handleW = 18;
  bool? _dragStart;
  double _dragX0 = 0;
  double _dragT0 = 0;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth - _handleW * 2;
        final d = widget.duration <= 0 ? 1.0 : widget.duration;
        double xOf(double t) => _handleW + t / d * w;
        Widget handle(bool isStart) {
          final x = xOf(isStart ? widget.start : widget.end);
          return Positioned(
            left: isStart ? x - _handleW : x,
            top: 0,
            bottom: 0,
            width: _handleW + 16,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              dragStartBehavior: DragStartBehavior.down,
              onHorizontalDragStart: (e) {
                _dragStart = isStart;
                _dragX0 = e.globalPosition.dx;
                _dragT0 = isStart ? widget.start : widget.end;
                HapticFeedback.selectionClick();
              },
              onHorizontalDragUpdate: (e) {
                final to = _dragT0 + (e.globalPosition.dx - _dragX0) / w * d;
                final (s, en) = dragTrimHandle(
                    start: widget.start, end: widget.end, duration: d, isStart: isStart, to: to);
                widget.onChanged(s, en, isStart);
              },
              onHorizontalDragEnd: (_) {
                _dragStart = null;
                widget.onDragEnd?.call();
              },
              child: Align(
                alignment: isStart ? Alignment.centerLeft : Alignment.centerRight,
                child: Container(
                  width: _handleW,
                  decoration: BoxDecoration(
                    gradient: AyahColors.goldVertical,
                    borderRadius: BorderRadius.horizontal(
                      left: Radius.circular(isStart ? 8 : 0),
                      right: Radius.circular(isStart ? 0 : 8),
                    ),
                    boxShadow: [
                      if (_dragStart == isStart)
                        BoxShadow(color: AyahColors.gold.withValues(alpha: 0.6), blurRadius: 10),
                    ],
                  ),
                  child: Icon(isStart ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
                      size: 18, color: AyahColors.ink),
                ),
              ),
            ),
          );
        }

        return SizedBox(
          height: widget.height,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _TrimPainter(
                    thumbs: widget.thumbs,
                    x0: _handleW,
                    w: w,
                    sx: xOf(widget.start),
                    ex: xOf(widget.end),
                  ),
                ),
              ),
              handle(true),
              handle(false),
            ],
          ),
        );
      }),
    );
  }
}

class _TrimPainter extends CustomPainter {
  final List<ui.Image?> thumbs;
  final double x0, w, sx, ex;
  _TrimPainter({required this.thumbs, required this.x0, required this.w, required this.sx, required this.ex});

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final rr = RRect.fromLTRBR(x0, 0, x0 + w, h, const Radius.circular(6));
    canvas.save();
    canvas.clipRRect(rr);
    canvas.drawRect(Rect.fromLTWH(x0, 0, w, h), Paint()..color = const Color(0xFF16352B));
    ui.Image? any;
    for (final i in thumbs) {
      if (i != null) {
        any = i;
        break;
      }
    }
    if (any != null) {
      final tileW = h * any.width / any.height;
      final n = math.max(1, (w / tileW).ceil());
      final paint = Paint()..filterQuality = FilterQuality.low;
      for (var k = 0; k < n; k++) {
        final idx = ((k + 0.5) / n * thumbs.length).floor().clamp(0, thumbs.length - 1);
        final img = thumbs[idx] ?? any;
        canvas.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
            Rect.fromLTWH(x0 + k * tileW, 0, tileW + 0.5, h), paint);
      }
    }
    // برا القص: معتّم.
    final dim = Paint()..color = const Color(0xB3000000);
    canvas.drawRect(Rect.fromLTRB(x0, 0, sx, h), dim);
    canvas.drawRect(Rect.fromLTRB(ex, 0, x0 + w, h), dim);
    canvas.restore();
    // إطار ذهبي حوالين الجزء المختار.
    final frame = Paint()
      ..color = AyahColors.gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawLine(Offset(sx, 1.5), Offset(ex, 1.5), frame);
    canvas.drawLine(Offset(sx, h - 1.5), Offset(ex, h - 1.5), frame);
  }

  @override
  bool shouldRepaint(covariant _TrimPainter o) =>
      o.sx != sx || o.ex != ex || o.w != w || !identical(o.thumbs, thumbs);
}
