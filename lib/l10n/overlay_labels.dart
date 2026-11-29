// أسماء عناصر المحرر وخياراته بلغة الواجهة (يوم 12). أسماء الـ enum العربية
// في lib/overlay تبقى للتقارير والاختبارات فقط؛ الواجهة تقرأ من هنا.
import 'package:flutter/widgets.dart';

import '../overlay/ayah_font.dart';
import '../overlay/overlay_colors.dart';
import '../overlay/overlay_layout.dart';
import '../overlay/overlay_style.dart';
import '../overlay/overlay_templates.dart';
import 'strings.dart';

extension OverlayLabels on BuildContext {
  String elementLabel(OverlayElement e) => tr('el.${e.name}');
  String ayahFontLabel(AyahFont f) => tr('font.${f.name}');
  String tafsirFontLabel(TafsirFont f) => tr('font.${f.name}');
  String backgroundLabel(OverlayBackgroundMode m) => tr('bg.${m.name}');
  String colorLabel(OverlayTextColor c) => tr('color.${c.name}');

  /// القوالب الجاهزة باسمها المترجم؛ قوالب المستخدم باسمها كما كتبه.
  String templateName(OverlayTemplate t) {
    if (!t.builtIn || !t.id.startsWith('builtin.')) return t.name;
    final key = 'tpl.${t.id.substring('builtin.'.length)}';
    final s = tr(key);
    return s == key ? t.name : s;
  }
}
