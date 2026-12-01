# مصادر بيانات القرآن والتفسير

ملف `quran_data.json.gz` بهذا المجلد هو دمج (merge) لمصدرين عامّين
موثوقين، مجهّز محلياً بسكريبت بايثون (غير مرفوع بالمستودع)، ومضغوط بصيغة
gzip ليبقى حجمه داخل APK صغير.

## 1. نص القرآن (الرسم العثماني)

- **المصدر الأصلي**: مشروع [Tanzil](https://tanzil.net) — نص موثّق ومُراجَع
  يدوياً على مصحف المدينة (طبعة حفص عن عاصم).
- **الترخيص**: Creative Commons Attribution 3.0 (CC BY 3.0).
- **طريقة الوصول**: عبر إصدار `ara-quranuthmanihaf` ("Quran Uthmani Hafs")
  من مستودع [fawazahmed0/quran-api](https://github.com/fawazahmed0/quran-api)
  (فرع `1`)، وهو نسخة مطابقة لنص الرسم العثماني الرسمي من مجمع الملك فهد
  (qurancomplex.gov.sa) بترميز Unicode قياسي.
- **عدد السجلات**: 6236 آية.

## 2. التفسير الميسر

- **المصدر**: "التفسير الميسر" الصادر عن **مجمع الملك فهد لطباعة المصحف
  الشريف** بالمدينة المنورة.
- **طريقة الوصول**: عبر إصدار `ara-kingfahadquranc` من نفس مستودع
  fawazahmed0/quran-api، المصدر الأصلي له Tanzil أيضاً (CC BY 3.0).
- **عدد السجلات**: 6236 آية (مطابقة تماماً لنص القرآن، تم التحقق برمجياً
  إنه كل آية إلها تفسير وبالعكس، بدون أي سجل ناقص).

## 3. معلومات مساعدة (الجزء / الصفحة / الربع / السجدة)

- من ملف `info.json` بنفس مستودع fawazahmed0/quran-api، وتشمل: رقم الجزء،
  رقم الصفحة بالمصحف المطبوع، رقم الربع (ruku)، رقم المنزل، وهل الآية فيها
  سجدة تلاوة.

## بنية الملف المدموج (quran_data.json.gz)

بعد فك الضغط (gzip)، الملف JSON بالشكل:

```json
{
  "version": 1,
  "surahs": [
    {"n": 1, "ar": "سُوْرَةُ الْفَاتِحَةِ", "en": "The Opening", "tr": "Al-Faatiha", "count": 7, "place": "meccan"}
  ],
  "ayahs": [
    {"s": 1, "a": 1, "t": "نص الآية بالرسم العثماني", "f": "نص التفسير الميسر", "j": 1, "p": 1, "r": 1, "m": 1, "sj": false}
  ]
}
```

المفاتيح مختصرة عمداً (s/a/t/f/j/p/r/m/sj) لتصغير حجم الملف؛ كود Dart بـ
`lib/data/quran_database.dart` بيحوّلها لأسماء حقول واضحة بجدولي SQLite
`surahs` و `ayahs`.

## لماذا هذا الاختيار

- النصّان (القرآن + التفسير الميسر) جايين من نفس العائلة المصدرية
  (Tanzil / مجمع الملك فهد)، وهذا يضمن مطابقة رقم الآية بين الاثنين
  بدقة 100% (تم التحقق برمجياً وقت التجهيز).
- "التفسير الميسر" بالتحديد هو المطلوب بخطة التطبيق (تفسير ميسّر ومختصر
  مناسب لعرضه مع كل آية بدون إطالة).

## 4. ترجمات معاني القرآن وترجمات التفسير (يوم 12)

كل الترجمات منقولة **حرفيًا** من موسوعة القرآن الكريم **QuranEnc.com** (مركز رواد
الترجمة، بالتعاون مع جهات علمية؛ والمراجعة بإشراف رواد)، نُزّلت بالـ API الرسمي
(`tool/translations/fetch_quranenc.py` عبر workflow `fetch-translations.yml`) وبُنيت
بـ `tool/translations/build_assets.py` الذي **لا يغيّر أي حرف** ويتحقق من أن الآيات
(السورة، الآية) مطابقة لملف المصحف بالضبط (6236). البصمات والمعلومات في
`translations/manifest.json`.

| الملف | اللغة | النوع | المترجم / الجهة | الإصدار | الحواشي |
|---|---|---|---|---|---|
| `english_saheeh` | English | ترجمة المعاني | Saheeh International — صادرة عن Noor International Center | 1.1.2 | 1613 |
| `indonesian_affairs` | Bahasa Indonesia | ترجمة المعاني | وزارة الشؤون الدينية الإندونيسية (Kemenag)، بإشراف رواد | 1.0.1 | 825 |
| `malay_basumayyah` | Bahasa Melayu | ترجمة المعاني | الشيخ عبد الله محمد بسميه (Tafsir Pimpinan Ar-Rahman) | غير مذكور بالـ API | 0 |
| `english_mokhtasar` | English | ترجمة تفسير | ترجمة **المختصر في تفسير القرآن الكريم** (مركز تفسير للدراسات القرآنية) | غير مذكور بالـ API | 0 |
| `indonesian_mokhtasar` | Bahasa Indonesia | ترجمة تفسير | ترجمة **المختصر في تفسير القرآن الكريم** (مركز تفسير) | غير مذكور بالـ API | 0 |

**شروط QuranEnc (بالحرف من الموقع):** "Contents of the translations can be downloaded
and re-published, with the following terms and conditions: 1. No modification, addition,
or deletion of the content. 2. Clearly referring to the publisher and the source
(QuranEnc.com). 3. Mentioning the version number when re-publishing the translation.
4. Keeping the transcript information inside the document. 5. Notifying the source
(QuranEnc.com) of any note on the translation. 6. Updating the translation according to
the latest version issued from the source (QuranEnc.com). 7. Inappropriate advertisements
must not be included when displaying translations of the meanings of the Noble Quran."

**ملاحظات مهمة:**
- **ترجمة التفسير ليست ترجمة "التفسير الميسر"**: لا توجد على QuranEnc ترجمة منشورة
  للميسر بهذه اللغات، فاعتمدنا ترجمة "المختصر في التفسير" (تفسير مختصر معتمد)،
  **بموافقة أنس (2026-11-29)، وبطلبه لا يُكتب اسم التفسير تحت كل ترجمة على الفيديو**
  (المصدر مذكور هنا وفي صفحة المصادر). **لا توجد ترجمة تفسير ملايوية** → الخيار
  مطفأ للملايوية.
- **العرض فوق الفيديو**: نخفي أرقام الحواشي فقط (`[12]`) ورقم الآية في أول النص
  (`255. `) لأن رقم الآية يظهر أصلًا؛ ولا نحذف أي كلمة. النص الكامل مع الحواشي
  يظهر في "مصحفي".
- **الملايوية**: المفتاح `malay_basumayyah` يعمل بالـ API لكنه غير مدرج بقائمة
  الترجمات، والإصدار غير مذكور. (إرشادات ماليزيا تطلب موافقة JAKIM/KDN لنشر نص
  القرآن رقميًا؛ قرار أنس 2026-11-29: المتابعة بدونها.)
- الاستخدام التجاري غير مذكور بشروط QuranEnc؛ قرار أنس: لا مشكلة (وقد لا يكون
  في التطبيق اشتراك مدفوع أصلًا).
- **أسماء السور بالحروف اللاتينية** (`translations/surah_names.json`): النقحرة الشائعة
  (`name_simple`: Al-Fatihah، Al-Baqarah، Ali 'Imran…) من Quran.com API v4، وهي واحدة
  في الإنجليزية والإندونيسية والملايوية. أسماء أعلام، لا ترجمة لمعاني القرآن.

## 5. أذكار الصباح والمساء (2026-12-01)

- **النص العربي والترجمة الإنجليزية**: "حصن المسلم" لسعيد بن علي بن وهف القحطاني (الفصل 27: أذكار
  الصباح والمساء، ٢٤ ذكرًا)، منسوخان حرفيًا من الواجهة البرمجية للمطورين لموقع hisnmuslim.com
  (`/api/ar/27.json` و`/api/en/27.json`) دون أي تعديل. الملف: `assets/adhkar/morning_evening.json`.
- **الملايو والإندونيسية**: لا يوجد مصدر رسمي قابل للتنزيل (الواجهة تدعم `ar` و`en` فقط). لا تُكتب ولا
  تُترجم آليًّا؛ تُضاف لاحقًا بمفتاحي `ms` و`id` في الملف نفسه من مصدر موثوق.
- **ترجمة تفسير للملايو (المختصر)**: غير موجودة في QuranEnc (فيها ترجمة واحدة للملايو: عبد الله بسميه).
