// يوم 13: صفحة "مصادر النص والتفسير والترجمات" (الإعدادات) بالأربع لغات.
// البيانات من lib/sources/app_sources.dart (والترجمات من TranslationCatalog).
// لا أزرار تقارير ولا أدوات مطوّر.
import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../sources/app_sources.dart';
import '../ui/app_theme.dart';
import '../ui/ayah_widgets.dart';

class SourcesScreen extends StatelessWidget {
  const SourcesScreen({super.key});

  String _langName(BuildContext context, String? code) =>
      code == null ? '' : context.tr('src.lang.$code');

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final all = appSources();
    Widget header(String key) => Padding(
          padding: const EdgeInsets.fromLTRB(6, 18, 6, 8),
          child: Text(context.tr(key),
              style: TextStyle(fontFamily: kUiFont, fontSize: 17, fontWeight: FontWeight.w700, color: p.accentText)),
        );
    Widget card(AppSource s) {
      final meta = [
        if (s.via != null) s.via!,
        if (s.version != null) context.tr('src.version', {'v': s.version!}),
        if (s.license != null) context.tr('src.license', {'l': s.license!}),
      ].join(' • ');
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: GlassCard(
          key: ValueKey('source-${s.name}'),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // اسم المصدر كما هو (لا يُترجم).
              Text(s.name,
                  style: TextStyle(fontFamily: kUiFont, fontSize: 15, fontWeight: FontWeight.w700, color: p.text)),
              const SizedBox(height: 4),
              Text(context.tr(s.descKey, {'lang': _langName(context, s.lang)}),
                  style: TextStyle(fontFamily: kUiFont, fontSize: 13.5, height: 1.5, color: p.text)),
              if (meta.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(meta, style: TextStyle(fontFamily: kUiFont, fontSize: 12.5, color: p.textMuted)),
              ],
              if (s.url != null) ...[
                const SizedBox(height: 4),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: SelectableText(s.url!,
                      style: TextStyle(fontFamily: kUiFont, fontSize: 12.5, color: p.accentText)),
                ),
              ],
            ],
          ),
        ),
      );
    }

    final children = <Widget>[
      GlassCard(
        highlight: true,
        padding: const EdgeInsets.all(14),
        child: Text(context.tr('src.intro'),
            style: TextStyle(fontFamily: kUiFont, fontSize: 13.5, height: 1.6, color: p.text)),
      ),
    ];
    for (final (g, key) in [
      (SourceGroup.quran, 'src.group.quran'),
      (SourceGroup.translations, 'src.group.translations'),
      (SourceGroup.fonts, 'src.group.fonts'),
      (SourceGroup.engine, 'src.group.engine'),
    ]) {
      children.add(header(key));
      if (g == SourceGroup.translations) {
        children.add(Padding(
          padding: const EdgeInsets.fromLTRB(6, 0, 6, 10),
          child: Text(context.tr('src.quranEncTerms'),
              style: TextStyle(fontFamily: kUiFont, fontSize: 12.5, height: 1.5, color: p.textMuted)),
        ));
      }
      children.addAll([for (final s in all) if (s.group == g) card(s)]);
    }
    children.add(const SizedBox(height: 8));
    children.add(Center(
      child: TextButton.icon(
        key: const ValueKey('sources-licenses'),
        icon: const Icon(Icons.description_outlined),
        label: Text(context.tr('src.openLicenses')),
        onPressed: () => showLicensePage(
            context: context, applicationName: context.tr('app.name'), applicationVersion: '0.1.0'),
      ),
    ));

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: FitText(context.tr('settings.sources'))),
      body: AyahBackground(
        child: SafeArea(
          child: ListView(
            key: const ValueKey('sources-list'),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
            children: children,
          ),
        ),
      ),
    );
  }
}
