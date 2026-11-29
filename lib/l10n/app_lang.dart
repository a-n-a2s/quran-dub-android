// لغات الواجهة الأربع (يوم 12، قرار أنس 2026-11-29). اسم كل لغة مكتوب
// بلغتها نفسها، والعربية وحدها من اليمين لليسار. النص القرآني والتفسير العربي
// يبقيان RTL دائمًا بغض النظر عن لغة الواجهة.
import 'package:flutter/widgets.dart';

enum AppLang {
  ar('ar', 'العربية', TextDirection.rtl),
  en('en', 'English', TextDirection.ltr),
  ms('ms', 'Bahasa Melayu', TextDirection.ltr),
  id('id', 'Bahasa Indonesia', TextDirection.ltr);

  final String code;

  /// اسم اللغة بلغتها نفسها (كما طلب أنس).
  final String nativeName;
  final TextDirection direction;
  const AppLang(this.code, this.nativeName, this.direction);

  bool get isRtl => direction == TextDirection.rtl;
  Locale get locale => Locale(code);

  /// ترتيب أعمدة جدول النصوص (`kStrings`): ar, en, ms, id.
  int get column => index;

  static AppLang? fromCode(String? code) {
    if (code == null) return null;
    final c = code.toLowerCase().split(RegExp('[-_]')).first;
    // "in" رمز أندرويد القديم للإندونيسية.
    if (c == 'in') return AppLang.id;
    for (final l in AppLang.values) {
      if (l.code == c) return l;
    }
    return null;
  }

  /// لغة الجهاز لو كانت وحدة من الأربع، وإلا العربية.
  static AppLang fromDevice(List<Locale> locales) {
    for (final l in locales) {
      final m = fromCode(l.languageCode);
      if (m != null) return m;
    }
    return AppLang.ar;
  }
}
