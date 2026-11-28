// "مصحفي" (يوم 11): بيانات المصحف الكامل جوا التطبيق، offline من قاعدة البيانات
// تبع يوم 2 (النص العثماني + عمود `page` من Tanzil = صفحات مصحف المدينة، 604).
//
// **قرار التخطيط (مش أسطر المصحف الـ 15 بالضبط)**: مطابقة أسطر طبعة المدينة
// بدها بيانات تخطيط الأسطر من مجمع الملك فهد + خطوط الصفحات الخاصة (QCF)، ورخصتها
// نفس رخصة KFGQPC اللي لسا بدها تأكيد كتابي، وكمان نصّنا (Tanzil) وخطنا (KFGQPC
// Hafs v18) قياساتهم غير خطوط الصفحات، فكسر الأسطر ما رح يطابق حتى لو جبنا
// البيانات. فالصفحة = **نفس آيات صفحة المصحف بالضبط** (من عمود `page`)، بنص مضبوط
// على الطرفين (justified) ومتّسق، بإطار مزخرف وعنوان السورة والبسملة. لو تأكدت
// الرخصة لاحقاً، التبديل بيصير بطبقة العرض بس (هالملف ما بيتغيّر).
//
// جزء صافي (بدون Flutter): بيشتغل بالاختبارات وبـ isolate.
import 'dart:convert';
import 'dart:io';

import '../matching/arabic_normalizer.dart';

/// عدد صفحات مصحف المدينة.
const int kMushafPages = 604;

/// نص البسملة (من 1:1، بنفس الرسم).
const String kBasmala = 'بِسۡمِ ٱللَّهِ ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ';

class MushafAyah {
  final int surah;
  final int ayah;
  final int page;
  final int juz;
  final String text;
  const MushafAyah(this.surah, this.ayah, this.page, this.juz, this.text);

  String get ref => '$surah:$ayah';
}

class MushafSurah {
  final int number;

  /// الاسم الكامل من قاعدة البيانات ("سُوْرَةُ البَقَرَةِ").
  final String fullName;
  final int ayahCount;
  final bool meccan;
  final int startPage;
  final int endPage;

  const MushafSurah({
    required this.number,
    required this.fullName,
    required this.ayahCount,
    required this.meccan,
    required this.startPage,
    required this.endPage,
  });

  /// الاسم بدون "سورة" ("البَقَرَةِ").
  String get name => surahShortName(fullName);
}

/// "سُوْرَةُ البَقَرَةِ" → "البَقَرَةِ".
String surahShortName(String full) {
  final s = full.trim();
  final sp = s.indexOf(' ');
  // (المبسّط بيحوّل ة → ه.)
  if (sp > 0 && ArabicNormalizer.simple(s.substring(0, sp)) == 'سوره') {
    return s.substring(sp + 1).trim();
  }
  return s;
}

/// قطعة من صفحة: بداية سورة (عنوان + بسملة) أو آية.
sealed class MushafBlock {
  const MushafBlock();
}

class SurahHeaderBlock extends MushafBlock {
  final MushafSurah surah;

  /// البسملة بتنكتب تحت العنوان (إلا الفاتحة لأنها آيتها الأولى، والتوبة).
  bool get showBasmala => surah.number != 1 && surah.number != 9;
  const SurahHeaderBlock(this.surah);
}

/// آيات متتالية ورا بعض (فقرة وحدة بالصفحة).
class AyahRunBlock extends MushafBlock {
  final List<MushafAyah> ayahs;
  const AyahRunBlock(this.ayahs);
}

class MushafPage {
  final int number;
  final List<MushafAyah> ayahs;

  /// رقم الجزء ببداية الصفحة (زي رأس المصحف).
  final int juz;

  /// السورة ببداية الصفحة (للرأس).
  final int surah;

  const MushafPage(this.number, this.ayahs, this.juz, this.surah);

  /// قطع العرض بالترتيب: عنوان كل سورة بتبلّش بالصفحة، وبعده آياتها.
  List<MushafBlock> blocks(MushafSurah Function(int) surahOf) {
    final out = <MushafBlock>[];
    var run = <MushafAyah>[];
    for (final a in ayahs) {
      if (a.ayah == 1) {
        if (run.isNotEmpty) out.add(AyahRunBlock(run));
        run = <MushafAyah>[];
        out.add(SurahHeaderBlock(surahOf(a.surah)));
      }
      run.add(a);
    }
    if (run.isNotEmpty) out.add(AyahRunBlock(run));
    return out;
  }

  bool contains(int surah, int ayah) => ayahs.any((a) => a.surah == surah && a.ayah == ayah);
}

/// فهرس المصحف كامل: الصفحات والسور ومكان كل آية.
class MushafIndex {
  final List<MushafPage> pages; // pages[0] = صفحة 1
  final List<MushafSurah> surahs; // surahs[0] = الفاتحة
  final Map<int, int> _pageOfRef; // surah*1000+ayah → page

  MushafIndex._(this.pages, this.surahs, this._pageOfRef);

  int get pageCount => pages.length;

  MushafPage page(int number) => pages[(number.clamp(1, pages.length)) - 1];

  MushafSurah surah(int number) => surahs[(number.clamp(1, surahs.length)) - 1];

  int? pageOf(int surah, int ayah) => _pageOfRef[surah * 1000 + ayah];

  /// السور اللي بتظهر بالصفحة (للرأس: اسم السورة).
  MushafSurah surahAtPage(int number) => surah(page(number).surah);

  /// [rows]: كل الآيات بالترتيب (surah, ayah, page, juz, text). [surahRows]: (number,
  /// fullName, ayahCount, meccan).
  factory MushafIndex.build(
    List<MushafAyah> rows,
    List<({int number, String fullName, int ayahCount, bool meccan})> surahRows,
  ) {
    final byPage = <int, List<MushafAyah>>{};
    final refs = <int, int>{};
    final start = <int, int>{};
    final end = <int, int>{};
    for (final a in rows) {
      byPage.putIfAbsent(a.page, () => <MushafAyah>[]).add(a);
      refs[a.surah * 1000 + a.ayah] = a.page;
      start[a.surah] = start[a.surah] == null || a.page < start[a.surah]! ? a.page : start[a.surah]!;
      end[a.surah] = end[a.surah] == null || a.page > end[a.surah]! ? a.page : end[a.surah]!;
    }
    final maxPage = byPage.keys.fold<int>(0, (m, p) => p > m ? p : m);
    final pages = <MushafPage>[];
    for (var p = 1; p <= maxPage; p++) {
      final list = byPage[p] ?? const <MushafAyah>[];
      list.sort((x, y) => x.surah != y.surah ? x.surah - y.surah : x.ayah - y.ayah);
      pages.add(MushafPage(
        p,
        List.unmodifiable(list),
        list.isEmpty ? (pages.isEmpty ? 1 : pages.last.juz) : list.first.juz,
        list.isEmpty ? (pages.isEmpty ? 1 : pages.last.surah) : list.first.surah,
      ));
    }
    final surahs = [
      for (final s in surahRows)
        MushafSurah(
          number: s.number,
          fullName: s.fullName,
          ayahCount: s.ayahCount,
          meccan: s.meccan,
          startPage: start[s.number] ?? 1,
          endPage: end[s.number] ?? 1,
        ),
    ]..sort((a, b) => a.number - b.number);
    return MushafIndex._(List.unmodifiable(pages), List.unmodifiable(surahs), refs);
  }

  /// من ملف الأصول المضغوط (نفس شكل يوم 2) — للاختبارات والـ isolate.
  factory MushafIndex.fromSeedJson(Map<String, dynamic> j) {
    final rows = [
      for (final a in (j['ayahs'] as List).cast<Map<String, dynamic>>())
        MushafAyah(a['s'] as int, a['a'] as int, a['p'] as int, a['j'] as int, a['t'] as String),
    ];
    final surahs = [
      for (final s in (j['surahs'] as List).cast<Map<String, dynamic>>())
        (
          number: s['n'] as int,
          fullName: s['ar'] as String,
          ayahCount: s['count'] as int,
          meccan: s['place'] == 'meccan',
        ),
    ];
    return MushafIndex.build(rows, surahs);
  }

  factory MushafIndex.fromSeedFile(String path) => MushafIndex.fromSeedJson(
      jsonDecode(utf8.decode(GZipCodec().decode(File(path).readAsBytesSync()))) as Map<String, dynamic>);

  /// كل الآيات بالترتيب.
  late final List<MushafAyah> allAyahs = [for (final p in pages) ...p.ayahs];

  /// النص المبسّط لكل آية (بنفس ترتيب [allAyahs])، بيتحسب مرة وحدة.
  late final List<String> simpleTexts = [for (final a in allAyahs) searchKey(a.text)];
}

/// مفتاح البحث بالنص: نفس "مفتاح الرسم" تبع المطابقة (بدون تشكيل ولا ألفات ولا
/// همزات ولا مسافات)، فـ "العالمين" بتلاقي "ٱلۡعَٰلَمِينَ" رغم فرق الرسم.
String searchKey(String text) => ArabicNormalizer.key(text);

/// نوع البحث اللي كتبه المستخدم.
sealed class MushafQuery {
  const MushafQuery();
}

/// "2:255" أو "البقرة 255" أو "٢:٢٥٥".
class RefQuery extends MushafQuery {
  final int surah;
  final int ayah;
  const RefQuery(this.surah, this.ayah);
}

/// اسم سورة أو رقمها ("الكهف"، "18").
class SurahQuery extends MushafQuery {
  final List<int> surahs;
  const SurahQuery(this.surahs);
}

/// بحث بنص الآية.
class TextQuery extends MushafQuery {
  final String text;
  const TextQuery(this.text);
}

class EmptyQuery extends MushafQuery {
  const EmptyQuery();
}

String _latinDigits(String s) {
  const ar = '٠١٢٣٤٥٦٧٨٩';
  const fa = '۰۱۲۳۴۵۶۷۸۹';
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final i = ar.indexOf(ch);
    final j = fa.indexOf(ch);
    b.write(i >= 0 ? '$i' : (j >= 0 ? '$j' : ch));
  }
  return b.toString();
}

/// مفتاح مقارنة أسماء السور: بدون "سورة"، وبمفتاح الرسم (بدون تشكيل ولا ألفات
/// ولا مسافات، فـ "آل عمران" = "اٰلِ عِمْرٰنَ")، وبدون لام "ال" بالأول.
String surahNameKey(String name) {
  var s = name.trim();
  final sp = s.indexOf(' ');
  if (sp > 0 && ArabicNormalizer.simple(s.substring(0, sp)) == 'سوره') s = s.substring(sp + 1);
  if (ArabicNormalizer.simple(s) == 'سوره') return '';
  var k = ArabicNormalizer.key(s);
  if (k.startsWith('ل') && k.length > 3) k = k.substring(1);
  return k;
}

/// السور اللي اسمها بيطابق [q] (بالأول: المطابق تماماً، بعدين اللي بيبلّش فيه،
/// بعدين اللي فيه).
List<int> matchSurahNames(String q, List<MushafSurah> surahs) {
  final k = surahNameKey(q);
  if (k.isEmpty) return const [];
  final exact = <int>[], prefix = <int>[], inside = <int>[];
  for (final s in surahs) {
    final n = surahNameKey(s.fullName);
    if (n == k) {
      exact.add(s.number);
    } else if (n.startsWith(k)) {
      prefix.add(s.number);
    } else if (k.length >= 2 && n.contains(k)) {
      inside.add(s.number);
    }
  }
  return [...exact, ...prefix, ...inside];
}

/// فهم اللي كتبه المستخدم بشريط "ابحث عن الآية".
MushafQuery parseMushafQuery(String raw, List<MushafSurah> surahs) {
  final q = _latinDigits(raw).replaceAll(RegExp(r'\s+'), ' ').trim();
  if (q.isEmpty) return const EmptyQuery();
  final ref = RegExp(r'^(\d{1,3})\s*[:：/.\-،,]\s*(\d{1,3})$').firstMatch(q);
  if (ref != null) {
    final s = int.parse(ref[1]!), a = int.parse(ref[2]!);
    if (s >= 1 && s <= surahs.length && a >= 1 && a <= surahs[s - 1].ayahCount) {
      return RefQuery(s, a);
    }
  }
  final num = RegExp(r'^\d{1,3}$').firstMatch(q);
  if (num != null) {
    final s = int.parse(q);
    if (s >= 1 && s <= surahs.length) return SurahQuery([s]);
  }
  // "البقرة 255" / "سورة البقرة آية 255".
  final named = RegExp(r'^(.+?)\s*(?:اية|آية|ايه|آيه)?\s*[:：]?\s*(\d{1,3})$').firstMatch(q);
  if (named != null) {
    final m = matchSurahNames(named[1]!, surahs);
    final a = int.parse(named[2]!);
    if (m.isNotEmpty && a >= 1 && a <= surahs[m.first - 1].ayahCount) return RefQuery(m.first, a);
  }
  final m = matchSurahNames(q, surahs);
  // اسم سورة (كلمة أو كلمتين) بيطابق: نعرض السورة (والبحث بالنص كمان بالشاشة).
  if (m.isNotEmpty && q.split(' ').length <= 3) return SurahQuery(m);
  return TextQuery(q);
}

/// بحث بالنص بدون قاعدة البيانات (نفس فكرة `searchAyahText`: النص المبسّط).
List<MushafAyah> searchMushafText(MushafIndex index, String q, {int limit = 50}) {
  final key = searchKey(q);
  if (key.length < 3) return const [];
  final out = <MushafAyah>[];
  final texts = index.simpleTexts;
  for (var i = 0; i < texts.length; i++) {
    if (texts[i].contains(key)) {
      out.add(index.allAyahs[i]);
      if (out.length >= limit) break;
    }
  }
  return out;
}
