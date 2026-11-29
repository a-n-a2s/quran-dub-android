// بيانات الترجمات المضمّنة (يوم 12): كاملة (6236 بكل ملف، لا نص فارغ)، بترتيب
// المصحف نفسه، مطابقة لبصمتها بالـ manifest (لم يتغيّر حرف)، وعيّنات حرفية من
// المصدر. والعرض فوق الفيديو لا يحذف إلا أرقام الحواشي ورقم الآية في البداية.
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_dub/overlay/overlay_translation.dart';
import 'package:quran_dub/translations/translation_repository.dart';

Map<String, dynamic> _gz(String path) =>
    jsonDecode(utf8.decode(gzip.decode(File(path).readAsBytesSync()))) as Map<String, dynamic>;

void main() {
  final quran = _gz('assets/quran/quran_data.json.gz');
  final ayahs = (quran['ayahs'] as List).cast<Map<String, dynamic>>();
  final manifest = (jsonDecode(File('assets/quran/translations/manifest.json').readAsStringSync()) as List)
      .cast<Map<String, dynamic>>();

  test('عدد آيات كل سورة = ملف المصحف (والمجموع 6236)', () {
    expect(kAyahCounts.length, 114);
    expect(kAyahCounts.fold<int>(0, (a, b) => a + b), 6236);
    final counts = List<int>.filled(114, 0);
    for (final a in ayahs) {
      counts[(a['s'] as int) - 1]++;
    }
    expect(counts, kAyahCounts);
    for (var i = 0; i < ayahs.length; i += 97) {
      expect(ayahIndex(ayahs[i]['s'] as int, ayahs[i]['a'] as int), i);
    }
    expect(ayahIndex(1, 1), 0);
    expect(ayahIndex(114, 6), 6235);
    expect(ayahIndex(1, 8), isNull);
    expect(ayahIndex(115, 1), isNull);
  });

  test('كل مصدر بالكتالوج له ملف، والملف كامل ومطابق لبصمته', () {
    expect(TranslationCatalog.all.length, manifest.length);
    for (final src in TranslationCatalog.all) {
      final f = File(src.asset);
      expect(f.existsSync(), isTrue, reason: src.key);
      final d = _gz(src.asset);
      final t = (d['t'] as List).cast<String>();
      expect(t.length, 6236, reason: src.key);
      expect(t.where((x) => x.trim().isEmpty), isEmpty, reason: src.key);
      expect(d['lang'], src.lang);
      final m = manifest.firstWhere((x) => x['key'] == src.key);
      expect(sha256.convert(utf8.encode(t.join('\n'))).toString(), m['sha256'], reason: src.key);
    }
  });

  test('اللغات: ترجمة معانٍ للثلاث، وترجمة تفسير للإنجليزية والإندونيسية فقط', () {
    for (final l in kTranslationLangs) {
      expect(TranslationCatalog.ayahFor(l), isNotNull, reason: l);
    }
    expect(TranslationCatalog.tafsirFor('en'), isNotNull);
    expect(TranslationCatalog.tafsirFor('id'), isNotNull);
    expect(TranslationCatalog.tafsirFor('ms'), isNull);
  });

  test('عيّنات حرفية من المصدر (QuranEnc)', () {
    String at(String key, int s, int a) =>
        ((_gz('assets/quran/translations/$key.json.gz')['t'] as List)[ayahIndex(s, a)!]) as String;
    expect(at('malay_basumayyah', 1, 1), 'Dengan nama Allah, Yang Maha Pemurah, lagi Maha Mengasihani.');
    expect(at('indonesian_affairs', 1, 2), 'Segala puji bagi Allah, Tuhan seluruh alam,');
    expect(at('english_saheeh', 1, 1), startsWith('In the name of Allāh,[2] the Entirely Merciful'));
    expect(at('english_saheeh', 112, 1), contains('He is Allāh'));
    expect(at('english_mokhtasar', 112, 1),
        '1. Say, O Messenger: He is Allah who is alone in being a deity. There is no deity except Him.');
    expect(at('malay_basumayyah', 112, 1), 'Katakanlah (wahai Muhammad): “(Tuhanku) ialah Allah Yang Maha Esa;');
  });

  test('العرض فوق الفيديو: يخفي أرقام الحواشي ورقم الآية في البداية فقط', () {
    expect(translationForOverlay('In the name of Allāh,[2] the Entirely Merciful, the Especially Merciful.[3]'),
        'In the name of Allāh, the Entirely Merciful, the Especially Merciful.');
    expect(translationForOverlay('[All] praise is [due] to Allāh, Lord[4] of the worlds -'),
        '[All] praise is [due] to Allāh, Lord of the worlds -');
    expect(translationForOverlay('255. Allah is the One'), 'Allah is the One');
    expect(translationForOverlay('Penyayang[1].'), 'Penyayang.');
    expect(translationForOverlay('Lord [4] of'), 'Lord of');
    // لا حذف لأي رقم داخل النص.
    expect(translationForOverlay('the 12 tribes'), 'the 12 tribes');
  });

  test('أسماء السور اللاتينية: 114 اسمًا', () {
    final j = jsonDecode(File('assets/quran/translations/surah_names.json').readAsStringSync());
    final names = (j['names'] as List).cast<String>();
    expect(names.length, 114);
    expect(names[0], 'Al-Fatihah');
    expect(names[1], 'Al-Baqarah');
    expect(names[111], 'Al-Ikhlas');
  });

  test('OverlayTranslation: JSON ذهابًا وإيابًا، واللغات غير المعروفة تُرفض', () {
    const t = OverlayTranslation(
        ayah: 'en', tafsir: 'id', tafsirMode: TafsirTranslationMode.both, surahRef: 'ms', reciterLatin: true);
    expect(OverlayTranslation.fromJson(jsonDecode(jsonEncode(t.toJson()))), t);
    expect(OverlayTranslation.fromJson({'ayah': 'fr'}).ayah, isNull);
    expect(t.languages, {'en', 'id', 'ms'});
    expect(OverlayTranslation.none.any, isFalse);
    const texts = OverlayTranslationTexts(surahNames: {'en': {2: 'Al-Baqarah'}});
    expect(texts.surahRefText('en', 2, 255), 'Al-Baqarah • Verse 255');
    expect(texts.surahRefText('id', 2, 255), 'Surah 2 • Ayat 255');
  });
}
