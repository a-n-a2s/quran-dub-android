// لوحة خيارات الآية بـ"مصحفي" (يوم 11): الكبسة على آية بتطلعها تحت. فيها نص
// الآية، والتفسير الميسر (من قاعدة البيانات)، والترجمة (يوم 12: ترجمة المعنى
// + الحواشي + ترجمة التفسير إن وُجدت، بلغة يختارها المستخدم ويتذكّرها التطبيق)،
// ونسخ، ومشاركة، وعلامة.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../mushaf/mushaf_data.dart';
import '../../mushaf/mushaf_repository.dart';
import '../../overlay/ayah_font.dart';
import '../../overlay/tafsir_display.dart';
import '../../platform/text_share.dart';
import '../../l10n/strings.dart';
import '../../overlay/overlay_translation.dart';
import '../../translations/translation_repository.dart';
import '../../ui/app_settings.dart';
import '../../ui/app_theme.dart';
import 'mushaf_page_view.dart' show kMushafFont;

/// نص النسخ والمشاركة: الآية بين قوسين + المرجع.
String ayahShareText(MushafAyah a, MushafSurah s) =>
    '﴿${a.text}﴾ [${surahShortName(s.fullName)}: ${toArabicIndic(a.ayah)}]';

Future<void> showAyahActions(
  BuildContext context, {
  required MushafIndex index,
  required MushafAyah ayah,
  bool openTafsir = false,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => AyahActionsPanel(index: index, ayah: ayah, openTafsir: openTafsir),
  );
}

class AyahActionsPanel extends StatefulWidget {
  final MushafIndex index;
  final MushafAyah ayah;
  final bool openTafsir;

  /// للاختبارات (اللقطات): تفسير جاهز بدل قاعدة البيانات.
  final String? tafsirForTest;
  final bool openTranslation;

  const AyahActionsPanel({
    super.key,
    required this.index,
    required this.ayah,
    this.openTafsir = false,
    this.tafsirForTest,
    this.openTranslation = false,
  });

  @override
  State<AyahActionsPanel> createState() => _AyahActionsPanelState();
}

class _AyahActionsPanelState extends State<AyahActionsPanel> {
  late bool _tafsirOpen = widget.openTafsir;
  late bool _trOpen = widget.openTranslation;
  Future<String?>? _tafsir;

  String get _trLang {
    final saved = AppSettings.mushafTranslationLang.value;
    if (isTranslationLang(saved)) return saved;
    final ui = AppSettings.effectiveLang;
    return ui == AppLang.ar ? 'en' : ui.code;
  }

  Future<String?> _loadTafsir() => _tafsir ??= widget.tafsirForTest != null
      ? Future.value(widget.tafsirForTest)
      : MushafRepository.instance.tafsir(widget.ayah.surah, widget.ayah.ayah);

  void _toast(String m) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.showSnackBar(SnackBar(content: Text(m), duration: const Duration(milliseconds: 1600)));
  }

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final a = widget.ayah;
    final s = widget.index.surah(a.surah);
    final media = MediaQuery.sizeOf(context);
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: media.height * 0.82),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Text(s.fullName,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(fontFamily: kMushafFont, fontSize: 22, color: p.accentText, height: 1.3)),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                      context.tr('mushaf.ayahPage', {
                        'a': context.strings.digits('${a.ayah}'),
                        'p': context.strings.digits('${a.page}'),
                      }),
                      style: TextStyle(fontFamily: kUiFont, fontSize: 13, color: p.textMuted)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                color: AyahColors.gold.withValues(alpha: 0.08),
                border: Border.all(color: AyahColors.gold.withValues(alpha: 0.35)),
              ),
              child: Text(
                '${AyahFont.kfgqpcHafs.prepare(a.text)} ${AyahFont.kfgqpcHafs.ayahNumberMark(a.ayah)}',
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: TextStyle(fontFamily: kMushafFont, fontSize: 24, height: 1.95, color: p.text),
              ),
            ),
            const SizedBox(height: 14),
            ValueListenableBuilder(
              valueListenable: MushafRepository.instance.bookmarks,
              builder: (_, b, __) {
                final marked = b.isMarked(a.surah, a.ayah);
                return Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _Action(
                      icon: Icons.menu_book_rounded,
                      label: context.tr('mushaf.tafsir'),
                      active: _tafsirOpen,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _tafsirOpen = !_tafsirOpen);
                      },
                    ),
                    _Action(
                      icon: Icons.translate_rounded,
                      label: context.tr('mushaf.translation'),
                      active: _trOpen,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _trOpen = !_trOpen);
                      },
                    ),
                    _Action(
                      icon: Icons.copy_rounded,
                      label: context.tr('mushaf.copy'),
                      onTap: () async {
                        await Clipboard.setData(ClipboardData(text: ayahShareText(a, s)));
                        HapticFeedback.lightImpact();
                        if (context.mounted) _toast(context.tr('mushaf.copied'));
                      },
                    ),
                    _Action(
                      icon: Icons.share_rounded,
                      label: context.tr('export.share'),
                      onTap: () async {
                        final ok = await TextShare.share(ayahShareText(a, s));
                        if (!ok && context.mounted) _toast(context.tr('export.shareFail'));
                      },
                    ),
                    _Action(
                      icon: marked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                      label: marked ? context.tr('mushaf.marked') : context.tr('mushaf.mark'),
                      active: marked,
                      onTap: () async {
                        HapticFeedback.lightImpact();
                        await MushafRepository.instance.toggleMark(a);
                      },
                    ),
                  ],
                );
              },
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: !_tafsirOpen
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: FutureBuilder<String?>(
                        future: _loadTafsir(),
                        builder: (_, snap) {
                          final t = snap.data;
                          return Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              color: p.card,
                              border: Border.all(color: p.cardBorder.withValues(alpha: 0.6)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(context.tr('mushaf.muyassar'),
                                    style: TextStyle(
                                        fontFamily: kUiFont,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: p.accentText)),
                                const SizedBox(height: 8),
                                Text(
                                  snap.connectionState != ConnectionState.done
                                      ? context.tr('mushaf.wait')
                                      : (t == null ? context.tr('mushaf.noTafsir') : TafsirDisplay.withFinalStop(t)),
                                  textDirection: TextDirection.rtl,
                                  style: TextStyle(fontFamily: 'Amiri', fontSize: 18, height: 1.8, color: p.text),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
            ),
            // الترجمة (يوم 12).
            AnimatedSize(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: !_trOpen
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: _TranslationBox(
                        key: ValueKey('mushaf-tr-$_trLang'),
                        surah: a.surah,
                        ayah: a.ayah,
                        lang: _trLang,
                        onLang: (l) async {
                          HapticFeedback.selectionClick();
                          await AppSettings.setMushafTranslationLang(l);
                          if (mounted) setState(() {});
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// صندوق الترجمة: أزرار اللغات، ثم ترجمة المعنى (نص المصدر كما هو) وحواشيها،
/// ثم ترجمة التفسير (المختصر في التفسير) إن وُجدت لهذه اللغة.
class _TranslationBox extends StatelessWidget {
  final int surah;
  final int ayah;
  final String lang;
  final ValueChanged<String> onLang;
  const _TranslationBox(
      {super.key, required this.surah, required this.ayah, required this.lang, required this.onLang});

  static const _names = {'en': 'English', 'id': 'Bahasa Indonesia', 'ms': 'Bahasa Melayu'};

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final repo = TranslationRepository.instance;
    // Amiri يغطي كل حروف الترجمات (ومنها ā ḥ ṣ ʿ).
    TextStyle body(double size) =>
        TextStyle(fontFamily: 'Amiri', fontSize: size, height: 1.6, color: p.text);
    Widget title(String t) => Text(t,
        style: TextStyle(fontFamily: kUiFont, fontSize: 13, fontWeight: FontWeight.w700, color: p.accentText));
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: p.card,
        border: Border.all(color: p.cardBorder.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final l in kTranslationLangs)
                ChoiceChip(
                  key: ValueKey('mushaf-lang-$l'),
                  label: Text(_names[l]!, textDirection: TextDirection.ltr),
                  selected: l == lang,
                  onSelected: (_) => onLang(l),
                ),
            ],
          ),
          const SizedBox(height: 12),
          FutureBuilder<List<TranslationData?>>(
            future: Future.wait([repo.ayah(lang), repo.tafsir(lang)]),
            builder: (_, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return Text(context.tr('mushaf.wait'), style: body(15));
              }
              if (snap.hasError || snap.data == null) {
                return Text(context.tr('mushaf.trNotFound'), style: body(15));
              }
              final tr = snap.data![0];
              final tf = snap.data![1];
              final text = tr?.at(surah, ayah);
              final fn = tr?.footnoteAt(surah, ayah);
              final tafsir = tf?.at(surah, ayah);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  title(context.tr('mushaf.trMeaning')),
                  const SizedBox(height: 6),
                  // نص المصدر حرفيًا (مع أرقام الحواشي كما هي).
                  Text(text ?? context.tr('mushaf.trNotFound'),
                      key: const ValueKey('mushaf-tr-text'),
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.left,
                      style: body(17)),
                  if (tr != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(tr.source.credit,
                          textDirection: TextDirection.ltr,
                          textAlign: TextAlign.left,
                          style: TextStyle(fontFamily: kUiFont, fontSize: 11, color: p.textMuted)),
                    ),
                  if (fn != null && fn.trim().isNotEmpty) ...[
                    const SizedBox(height: 10),
                    title(context.tr('mushaf.notes')),
                    const SizedBox(height: 4),
                    Text(fn,
                        textDirection: TextDirection.ltr,
                        textAlign: TextAlign.left,
                        style: body(14).copyWith(color: p.textMuted)),
                  ],
                  if (tafsir != null) ...[
                    const SizedBox(height: 14),
                    title(context.tr('mushaf.trTafsir')),
                    const SizedBox(height: 6),
                    Text(tafsir, textDirection: TextDirection.ltr, textAlign: TextAlign.left, style: body(16)),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}


class _Action extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? badge;
  final bool active;
  final bool dim;
  final VoidCallback onTap;
  const _Action({
    required this.icon,
    required this.label,
    required this.onTap,
    this.badge,
    this.active = false,
    this.dim = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final fg = active ? AyahColors.ink : (dim ? p.textMuted : p.text);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 92,
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: active ? AyahColors.goldGradient : null,
          color: active ? null : p.card,
          border: Border.all(color: active ? Colors.transparent : p.cardBorder.withValues(alpha: 0.6)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 24, color: active ? AyahColors.ink : (dim ? p.textMuted : p.accentText)),
            const SizedBox(height: 4),
            Text(label,
                style: TextStyle(fontFamily: kUiFont, fontSize: 12.5, fontWeight: FontWeight.w600, color: fg)),
            if (badge != null)
              Text(badge!, style: TextStyle(fontFamily: kUiFont, fontSize: 9.5, color: p.textMuted)),
          ],
        ),
      ),
    );
  }
}
