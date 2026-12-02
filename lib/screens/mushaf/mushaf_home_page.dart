// تبويب "مصحفي" (يوم 11): البحث "ابحث عن الآية"، "تابع القراءة"، والفهرس
// (114 سورة: رقمها بنجمة ذهبية، اسمها بالخط العثماني، مكية/مدنية، عدد الآيات،
// صفحة البداية). الكبسة على سورة بتفتحها بالقارئ.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../mushaf/mushaf_bookmarks.dart';
import '../../mushaf/mushaf_data.dart';
import '../../mushaf/mushaf_repository.dart';
import '../../overlay/ayah_font.dart';
import '../../ui/app_theme.dart';
import '../../ui/ayah_widgets.dart';
import 'mushaf_page_view.dart' show kMushafFont;
import 'mushaf_reader_screen.dart';
import '../../l10n/strings.dart';
import '../../l10n/surah_names.dart';
import '../khatma_screens.dart';

class MushafHomePage extends StatefulWidget {
  /// للاختبارات (اللقطات): نص بحث مبدئي.
  final String initialQuery;
  const MushafHomePage({super.key, this.initialQuery = ''});

  @override
  State<MushafHomePage> createState() => _MushafHomePageState();
}

class _MushafHomePageState extends State<MushafHomePage> {
  late final Future<MushafIndex> _index = MushafRepository.instance.index();
  late final _search = TextEditingController(text: widget.initialQuery);
  String _q = '';

  @override
  void initState() {
    super.initState();
    _q = widget.initialQuery;
    MushafRepository.instance.loadBookmarks();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _open(MushafIndex idx, int page, {({int surah, int ayah})? highlight}) async {
    HapticFeedback.selectionClick();
    FocusScope.of(context).unfocus();
    await Navigator.of(context).push(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 320),
      pageBuilder: (_, __, ___) => MushafReaderScreen(index: idx, initialPage: page, highlight: highlight),
      transitionsBuilder: (_, a, __, child) => FadeTransition(
        opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
        child: ScaleTransition(scale: Tween(begin: 0.97, end: 1.0).animate(a), child: child),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return FutureBuilder<MushafIndex>(
      future: _index,
      builder: (context, snap) {
        final idx = snap.data;
        return CustomScrollView(
          physics: const BouncingScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 4),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(context.tr('nav.mushaf'),
                              style: TextStyle(
                                  fontFamily: kUiFont, fontSize: 28, fontWeight: FontWeight.w700, color: p.text)),
                          Text(context.tr('mushaf.subtitle'),
                              style: TextStyle(fontFamily: kUiFont, fontSize: 13, color: p.textMuted)),
                        ],
                      ),
                    ),
                    ShaderMask(
                      shaderCallback: (r) => AyahColors.goldVertical.createShader(r),
                      child: const Icon(Icons.menu_book_rounded, size: 40, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
              sliver: SliverToBoxAdapter(
                child: TextField(
                  controller: _search,
                  textInputAction: TextInputAction.search,
                  onChanged: (v) => setState(() => _q = v),
                  style: TextStyle(fontFamily: kUiFont, fontSize: 16, color: p.text),
                  decoration: InputDecoration(
                    hintText: context.tr('mushaf.search'),
                    prefixIcon: Icon(Icons.search_rounded, color: p.accentText),
                    suffixIcon: _q.isEmpty
                        ? null
                        : IconButton(
                            tooltip: context.tr('mushaf.clear'),
                            onPressed: () => setState(() {
                              _search.clear();
                              _q = '';
                            }),
                            icon: Icon(Icons.close_rounded, color: p.textMuted),
                          ),
                    helperText: _q.isEmpty ? context.tr('mushaf.searchHelp') : null,
                    helperMaxLines: 3,
                  ),
                ),
              ),
            ),
            if (idx == null)
              const SliverToBoxAdapter(
                child: Padding(padding: EdgeInsets.all(40), child: Center(child: GoldLoader())),
              )
            else if (_q.trim().isNotEmpty)
              ..._results(idx)
            else ...[
              const SliverPadding(
                padding: EdgeInsets.fromLTRB(20, 10, 20, 0),
                sliver: SliverToBoxAdapter(child: KhatmaEntryCard()),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                sliver: SliverToBoxAdapter(
                  child: ValueListenableBuilder<MushafBookmarks>(
                    valueListenable: MushafRepository.instance.bookmarks,
                    builder: (_, b, __) {
                      final page = b.continuePage;
                      if (page == null) return const SizedBox.shrink();
                      return _ContinueCard(
                        index: idx,
                        page: page,
                        saved: b.savedPage != null,
                        onTap: () => _open(idx, page),
                      );
                    },
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
                sliver: SliverToBoxAdapter(child: SectionTitle(context.tr('mushaf.surahs'))),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                sliver: SliverList.separated(
                  itemCount: idx.surahs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) => SurahTile(surah: idx.surahs[i], onTap: () => _open(idx, idx.surahs[i].startPage)),
                ),
              ),
            ],
            const SliverToBoxAdapter(child: SizedBox(height: 120)),
          ],
        );
      },
    );
  }

  List<Widget> _results(MushafIndex idx) {
    final p = AyahPalette.of(context);
    final q = parseMushafQuery(_q, idx.surahs);
    final surahs = <MushafSurah>[];
    final ayahs = <MushafAyah>[];
    switch (q) {
      case RefQuery(:final surah, :final ayah):
        final pg = idx.pageOf(surah, ayah);
        if (pg != null) {
          ayahs.add(idx.page(pg).ayahs.firstWhere((a) => a.surah == surah && a.ayah == ayah));
        }
      case SurahQuery(surahs: final list):
        surahs.addAll(list.map(idx.surah));
        ayahs.addAll(searchMushafText(idx, _q, limit: 30));
      case TextQuery(:final text):
        ayahs.addAll(searchMushafText(idx, text));
      case EmptyQuery():
        break;
    }
    final count = surahs.length + ayahs.length;
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(22, 8, 22, 8),
        sliver: SliverToBoxAdapter(
          child: Text(
            count == 0
                ? context.tr('mushaf.noResults')
                : context.tr('mushaf.results', {'n': '${context.strings.digits('$count')}${ayahs.length >= 50 ? '+' : ''}'}),
            style: TextStyle(fontFamily: kUiFont, fontSize: 13, color: p.textMuted),
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        sliver: SliverList.separated(
          itemCount: count,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (_, i) {
            if (i < surahs.length) {
              final s = surahs[i];
              return SurahTile(surah: s, onTap: () => _open(idx, s.startPage));
            }
            final a = ayahs[i - surahs.length];
            return SearchResultTile(
              index: idx,
              ayah: a,
              onGo: () => _open(idx, a.page, highlight: (surah: a.surah, ayah: a.ayah)),
            );
          },
        ),
      ),
    ];
  }
}

class _ContinueCard extends StatelessWidget {
  final MushafIndex index;
  final int page;
  final bool saved;
  final VoidCallback onTap;
  const _ContinueCard({required this.index, required this.page, required this.saved, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final s = index.surahAtPage(page);
    return GlassCard(
      highlight: true,
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AyahColors.goldGradient),
            child: Icon(saved ? Icons.bookmark_rounded : Icons.history_rounded, color: AyahColors.ink),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr('mushaf.continue', {'p': page}),
                    style: TextStyle(fontFamily: kUiFont, fontSize: 16, fontWeight: FontWeight.w700, color: p.text)),
                // اسم السورة بالخط العثماني، والأرقام بخط الواجهة (خط المصحف بيرسم
                // الأرقام كعلامة نهاية آية).
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text.rich(
                  TextSpan(children: [
                    TextSpan(
                        text: s.fullName,
                        style: TextStyle(fontFamily: kMushafFont, fontSize: 15, height: 1.5, color: p.accentText)),
                    TextSpan(
                        text: '  •  ${context.tr('mushaf.juz', {'n': index.page(page).juz})}',
                        style: TextStyle(fontFamily: kUiFont, fontSize: 12.5, color: p.textMuted)),
                  ]),
                  maxLines: 1,
                  softWrap: false,
                ),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: AyahColors.gold, size: 30),
        ],
      ),
    );
  }
}

/// سطر سورة بالفهرس.
class SurahTile extends StatelessWidget {
  final MushafSurah surah;
  final VoidCallback onTap;
  const SurahTile({super.key, required this.surah, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return GlassCard(
      radius: 20,
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
      child: Row(
        children: [
          _StarNumber(surah.number),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(surah.name,
                    maxLines: 1,
                    style: TextStyle(fontFamily: kMushafFont, fontSize: 23, height: 1.45, color: p.text)),
                Text(
                    '${context.tr(surah.meccan ? 'mushaf.meccan' : 'mushaf.medinan')} • '
                    '${context.tr(surah.ayahCount <= 10 && surah.ayahCount >= 3 ? 'mushaf.ayatFew' : 'mushaf.ayatMany', {'n': surah.ayahCount})}'
                    '${context.appLang == AppLang.ar ? '' : ' • ${SurahNames.instance.latin(surah.number) ?? ''}'}',
                    style: TextStyle(fontFamily: kUiFont, fontSize: 12, color: p.textMuted)),
              ],
            ),
          ),
          Column(
            children: [
              Text(context.tr('mushaf.page'), style: TextStyle(fontFamily: kUiFont, fontSize: 10.5, color: p.textMuted)),
              Text(context.strings.digits('${surah.startPage}'),
                  style: TextStyle(fontFamily: kUiFont, fontSize: 16, fontWeight: FontWeight.w700, color: p.accentText)),
            ],
          ),
        ],
      ),
    );
  }
}

/// رقم السورة جوا نجمة ثمانية ذهبية (زخرفة خفيفة).
class _StarNumber extends StatelessWidget {
  final int n;
  const _StarNumber(this.n);

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    return SizedBox(
      width: 46,
      height: 46,
      child: CustomPaint(
        painter: _StarPainter(),
        child: Center(
          child: Text(context.strings.digits('$n'),
              style: TextStyle(fontFamily: kUiFont, fontSize: n > 99 ? 12.5 : 14, fontWeight: FontWeight.w700, color: p.text)),
        ),
      ),
    );
  }
}

class _StarPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 2;
    final sq = Rect.fromCenter(center: c, width: r * 1.42, height: r * 1.42);
    final stroke = Paint()
      ..color = AyahColors.gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final fill = Paint()..color = AyahColors.gold.withValues(alpha: 0.12);
    // مربعين متراكبين (واحد مدوّر 45°) = نجمة ثمانية.
    canvas.drawRect(sq, fill);
    canvas.drawRect(sq, stroke);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(0.7853981633974483);
    canvas.translate(-c.dx, -c.dy);
    canvas.drawRect(sq, fill);
    canvas.drawRect(sq, stroke);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _StarPainter old) => false;
}

/// نتيجة بحث: نص الآية، السورة، رقم الآية، الصفحة، وزر "اذهب".
class SearchResultTile extends StatelessWidget {
  final MushafIndex index;
  final MushafAyah ayah;
  final VoidCallback onGo;
  const SearchResultTile({super.key, required this.index, required this.ayah, required this.onGo});

  @override
  Widget build(BuildContext context) {
    final p = AyahPalette.of(context);
    final s = index.surah(ayah.surah);
    return GlassCard(
      radius: 20,
      onTap: onGo,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${AyahFont.kfgqpcHafs.prepare(ayah.text)} ${AyahFont.kfgqpcHafs.ayahNumberMark(ayah.ayah)}',
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontFamily: kMushafFont, fontSize: 20, height: 1.9, color: p.text),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  context.tr('mushaf.resultLine', {'s': s.name, 'a': ayah.ayah, 'p': ayah.page}),
                  style: TextStyle(fontFamily: kUiFont, fontSize: 12.5, color: p.accentText),
                ),
              ),
              GoldButton(
                label: context.tr('mushaf.go'),
                icon: Icons.menu_book_rounded,
                height: 36,
                fontSize: 13.5,
                expand: false,
                onPressed: onGo,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
