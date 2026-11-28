// لوحة خيارات الآية بـ"مصحفي" (يوم 11): الكبسة على آية بتطلعها تحت. فيها نص
// الآية، والتفسير الميسر (شغّال، من قاعدة البيانات)، والترجمة ("تضاف لاحقاً" —
// الترجمات يوم 12)، ونسخ، ومشاركة، وعلامة.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../mushaf/mushaf_data.dart';
import '../../mushaf/mushaf_repository.dart';
import '../../overlay/ayah_font.dart';
import '../../overlay/tafsir_display.dart';
import '../../platform/text_share.dart';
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
    builder: (ctx) => Directionality(
      textDirection: TextDirection.rtl,
      child: AyahActionsPanel(index: index, ayah: ayah, openTafsir: openTafsir),
    ),
  );
}

class AyahActionsPanel extends StatefulWidget {
  final MushafIndex index;
  final MushafAyah ayah;
  final bool openTafsir;

  /// للاختبارات (اللقطات): تفسير جاهز بدل قاعدة البيانات.
  final String? tafsirForTest;

  const AyahActionsPanel({
    super.key,
    required this.index,
    required this.ayah,
    this.openTafsir = false,
    this.tafsirForTest,
  });

  @override
  State<AyahActionsPanel> createState() => _AyahActionsPanelState();
}

class _AyahActionsPanelState extends State<AyahActionsPanel> {
  late bool _tafsirOpen = widget.openTafsir;
  Future<String?>? _tafsir;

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
                    style: TextStyle(fontFamily: kMushafFont, fontSize: 22, color: p.accentText, height: 1.3)),
                const SizedBox(width: 10),
                Text('• الآية ${toArabicIndic(a.ayah)} • صفحة ${toArabicIndic(a.page)}',
                    style: TextStyle(fontFamily: kUiFont, fontSize: 13, color: p.textMuted)),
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
                      label: 'التفسير',
                      active: _tafsirOpen,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _tafsirOpen = !_tafsirOpen);
                      },
                    ),
                    _Action(
                      icon: Icons.translate_rounded,
                      label: 'الترجمة',
                      badge: 'تُضاف لاحقًا',
                      dim: true,
                      onTap: () => _toast('الترجمات (الإنجليزية والإندونيسية والماليزية) ستُضاف قريبًا'),
                    ),
                    _Action(
                      icon: Icons.copy_rounded,
                      label: 'نسخ',
                      onTap: () async {
                        await Clipboard.setData(ClipboardData(text: ayahShareText(a, s)));
                        HapticFeedback.lightImpact();
                        _toast('نُسخت الآية');
                      },
                    ),
                    _Action(
                      icon: Icons.share_rounded,
                      label: 'مشاركة',
                      onTap: () async {
                        final ok = await TextShare.share(ayahShareText(a, s));
                        if (!ok) _toast('تعذّر فتح المشاركة');
                      },
                    ),
                    _Action(
                      icon: marked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                      label: marked ? 'معلّمة' : 'علامة',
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
                                Text('التفسير الميسر',
                                    style: TextStyle(
                                        fontFamily: kUiFont,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: p.accentText)),
                                const SizedBox(height: 8),
                                Text(
                                  snap.connectionState != ConnectionState.done
                                      ? 'لحظة…'
                                      : (t == null ? 'لم يُعثَر على التفسير' : TafsirDisplay.withFinalStop(t)),
                                  style: TextStyle(fontFamily: 'Amiri', fontSize: 18, height: 1.8, color: p.text),
                                ),
                              ],
                            ),
                          );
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
