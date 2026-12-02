#!/usr/bin/env python3
"""يولّد assets/guide/guide.json: دليل الوضوء والصلاة والعمرة والحج، خطوات متسلسلة بحسب السنة.

المصادر الأصلية: الأحاديث الصحيحة المذكورة بكل خطوة (البخاري، مسلم، أبو داود، الترمذي،
ابن ماجه، أحمد) وبخاصة حديث جابر الطويل في صفة حج النبي ﷺ (مسلم 1218)، وكتاب
«صفة صلاة النبي ﷺ» للألباني، وفتاوى اللجنة الدائمة وابن باز وابن عثيمين في المناسك.
المختصر للتعليم لا يغني عن سؤال أهل العلم في الحالات الخاصة. تشغيل: python3 tool/guide/build_guide.py
"""
import json, os

SECTIONS = ["wudu", "prayer", "umrah", "hajj"]

# (id, section, titles(ar,en,ms,id), bodies(ar,en,ms,id), dua|None, ref(ar,en))
# dua = (نص عربي, English, Melayu, Indonesia)
S = []
def add(i, sec, t, b, dua, ref): S.append((i, sec, t, b, dua, ref))

# ───────── الوضوء ─────────
add("w1","wudu",
 ("النية والتسمية","Intention and Bismillah","Niat dan Bismillah","Niat dan Bismillah"),
 ("انوِ الوضوء بقلبك دون تلفظ، وقل «بسم الله» قبل أن تبدأ.","Intend wudu in your heart without saying it aloud, then say “Bismillah” before you begin.","Berniat wuduk dalam hati tanpa melafazkannya, kemudian ucapkan “Bismillah” sebelum bermula.","Berniat wudu dalam hati tanpa melafalkannya, lalu ucapkan “Bismillah” sebelum memulai."),
 ("بِسْمِ اللَّهِ","In the name of Allah","Dengan nama Allah","Dengan nama Allah"),
 ("البخاري 1، أبو داود 101","al-Bukhari 1, Abu Dawud 101"))
add("w2","wudu",
 ("غسل الكفين","Wash the hands","Basuh kedua tapak tangan","Cuci kedua telapak tangan"),
 ("اغسل كفيك ثلاث مرات.","Wash both hands three times.","Basuh kedua tapak tangan tiga kali.","Cuci kedua telapak tangan tiga kali."),
 None,("البخاري 159، مسلم 226","al-Bukhari 159, Muslim 226"))
add("w3","wudu",
 ("المضمضة والاستنشاق","Rinse mouth and nose","Berkumur dan menyedut air ke hidung","Berkumur dan menghirup air ke hidung"),
 ("تمضمض واستنشق بالماء ثم استنثر، ثلاث مرات.","Rinse your mouth, sniff water into the nose and blow it out, three times.","Berkumur, sedut air ke hidung lalu hembuskannya, tiga kali.","Berkumur, hirup air ke hidung lalu hembuskan, tiga kali."),
 None,("البخاري 159، مسلم 226","al-Bukhari 159, Muslim 226"))
add("w4","wudu",
 ("غسل الوجه","Wash the face","Basuh muka","Basuh wajah"),
 ("اغسل وجهك ثلاثًا من منبت شعر الرأس إلى أسفل الذقن، ومن الأذن إلى الأذن.","Wash your face three times, from the hairline to the chin and from ear to ear.","Basuh muka tiga kali, dari tempat tumbuh rambut hingga bawah dagu dan dari telinga ke telinga.","Basuh wajah tiga kali, dari batas tumbuh rambut sampai bawah dagu dan dari telinga ke telinga."),
 None,("البخاري 159، سورة المائدة 6","al-Bukhari 159, Quran 5:6"))
add("w5","wudu",
 ("غسل اليدين إلى المرفقين","Wash the arms to the elbows","Basuh tangan hingga siku","Basuh tangan sampai siku"),
 ("اغسل يدك اليمنى ثم اليسرى مع المرفقين، ثلاث مرات.","Wash the right arm then the left, including the elbows, three times each.","Basuh tangan kanan kemudian kiri termasuk siku, tiga kali.","Basuh tangan kanan kemudian kiri termasuk siku, tiga kali."),
 None,("البخاري 159، سورة المائدة 6","al-Bukhari 159, Quran 5:6"))
add("w6","wudu",
 ("مسح الرأس والأذنين","Wipe the head and ears","Sapu kepala dan telinga","Usap kepala dan telinga"),
 ("امسح رأسك كله مرة واحدة من مقدمته إلى قفاه ثم تعود، وامسح أذنيك.","Wipe your whole head once, from front to back and return, then wipe your ears.","Sapu seluruh kepala sekali dari depan ke belakang dan kembali, kemudian sapu kedua telinga.","Usap seluruh kepala sekali dari depan ke belakang dan kembali, lalu usap kedua telinga."),
 None,("البخاري 185، أبو داود 135","al-Bukhari 185, Abu Dawud 135"))
add("w7","wudu",
 ("غسل القدمين","Wash the feet","Basuh kaki","Basuh kaki"),
 ("اغسل رجلك اليمنى ثم اليسرى مع الكعبين، ثلاث مرات.","Wash the right foot then the left, including the ankles, three times each.","Basuh kaki kanan kemudian kiri termasuk buku lali, tiga kali.","Basuh kaki kanan kemudian kiri termasuk mata kaki, tiga kali."),
 None,("البخاري 159، سورة المائدة 6","al-Bukhari 159, Quran 5:6"))
add("w8","wudu",
 ("الدعاء بعد الوضوء","Supplication after wudu","Doa selepas wuduk","Doa setelah wudu"),
 ("قل بعد الفراغ من الوضوء الشهادتين، وإن شئت فزد الدعاء الآخر.","When you finish, say the testimony of faith, and you may add the second supplication.","Selepas selesai, ucapkan dua kalimah syahadah dan boleh ditambah doa kedua.","Setelah selesai, ucapkan dua kalimat syahadat dan boleh ditambah doa kedua."),
 ("أَشْهَدُ أَنْ لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، وَأَشْهَدُ أَنَّ مُحَمَّدًا عَبْدُهُ وَرَسُولُهُ. اللَّهُمَّ اجْعَلْنِي مِنَ التَّوَّابِينَ وَاجْعَلْنِي مِنَ الْمُتَطَهِّرِينَ",
  "I bear witness that there is no god but Allah alone, with no partner, and that Muhammad is His servant and messenger. O Allah, make me among those who repent and among those who purify themselves.",
  "Aku bersaksi bahawa tiada tuhan selain Allah yang Esa, tiada sekutu bagi-Nya, dan Muhammad hamba dan rasul-Nya. Ya Allah, jadikanlah aku daripada golongan yang bertaubat dan yang menyucikan diri.",
  "Aku bersaksi bahwa tiada tuhan selain Allah Yang Esa, tiada sekutu bagi-Nya, dan Muhammad hamba dan rasul-Nya. Ya Allah, jadikanlah aku termasuk orang-orang yang bertobat dan yang bersuci."),
 ("مسلم 234، الترمذي 55","Muslim 234, al-Tirmidhi 55"))

# ───────── الصلاة ─────────
add("p1","prayer",
 ("الاستقبال والنية وتكبيرة الإحرام","Face the qibla, intend, and say the opening takbir","Mengadap kiblat, berniat dan takbiratul ihram","Menghadap kiblat, berniat, dan takbiratul ihram"),
 ("استقبل القبلة وانوِ الصلاة بقلبك، ثم كبّر رافعًا يديك حذو منكبيك.","Face the qibla, intend the prayer in your heart, then say takbir raising your hands to shoulder level.","Mengadap kiblat, berniat solat dalam hati, kemudian bertakbir sambil mengangkat tangan setinggi bahu.","Menghadap kiblat, berniat salat dalam hati, lalu bertakbir sambil mengangkat tangan setinggi bahu."),
 ("اللَّهُ أَكْبَرُ","Allah is the Greatest","Allah Maha Besar","Allah Maha Besar"),
 ("البخاري 735، مسلم 390","al-Bukhari 735, Muslim 390"))
add("p2","prayer",
 ("وضع اليدين ودعاء الاستفتاح","Place the hands and say the opening supplication","Letak tangan dan baca doa iftitah","Letakkan tangan dan baca doa iftitah"),
 ("ضع يدك اليمنى على اليسرى على صدرك، ثم اقرأ دعاء الاستفتاح.","Place the right hand over the left on your chest, then recite the opening supplication.","Letakkan tangan kanan di atas kiri pada dada, kemudian baca doa iftitah.","Letakkan tangan kanan di atas kiri pada dada, lalu baca doa iftitah."),
 ("سُبْحَانَكَ اللَّهُمَّ وَبِحَمْدِكَ، وَتَبَارَكَ اسْمُكَ، وَتَعَالَى جَدُّكَ، وَلَا إِلَهَ غَيْرُكَ",
  "Glory and praise to You, O Allah. Blessed is Your name, exalted is Your majesty, and there is no god but You.",
  "Maha Suci Engkau ya Allah dan segala puji bagi-Mu. Maha berkat nama-Mu, Maha Tinggi kebesaran-Mu dan tiada tuhan selain-Mu.",
  "Maha Suci Engkau ya Allah dan segala puji bagi-Mu. Maha berkah nama-Mu, Maha Tinggi kebesaran-Mu, dan tiada tuhan selain-Mu."),
 ("أبو داود 775، الترمذي 242، النسائي 899","Abu Dawud 775, al-Tirmidhi 242, al-Nasa'i 899"))
add("p3","prayer",
 ("الاستعاذة والبسملة وقراءة الفاتحة","Seek refuge, Basmala and recite al-Fatiha","Isti'azah, basmalah dan bacaan al-Fatihah","Isti'azah, basmalah, dan bacaan al-Fatihah"),
 ("استعذ بالله من الشيطان، وسمِّ الله، واقرأ سورة الفاتحة؛ فلا صلاة لمن لم يقرأ بها.","Seek refuge in Allah from Satan, say Bismillah and recite al-Fatiha; there is no prayer without it.","Berlindung kepada Allah daripada syaitan, ucap Bismillah dan baca surah al-Fatihah; tiada solat tanpanya.","Berlindung kepada Allah dari setan, ucapkan Bismillah dan baca surah al-Fatihah; tiada salat tanpanya."),
 ("أَعُوذُ بِاللَّهِ مِنَ الشَّيْطَانِ الرَّجِيمِ، بِسْمِ اللَّهِ الرَّحْمَنِ الرَّحِيمِ",
  "I seek refuge in Allah from the accursed Satan. In the name of Allah, the Most Gracious, the Most Merciful.",
  "Aku berlindung kepada Allah daripada syaitan yang direjam. Dengan nama Allah Yang Maha Pemurah lagi Maha Penyayang.",
  "Aku berlindung kepada Allah dari setan yang terkutuk. Dengan nama Allah Yang Maha Pengasih lagi Maha Penyayang."),
 ("البخاري 756، مسلم 394","al-Bukhari 756, Muslim 394"))
add("p4","prayer",
 ("قراءة سورة بعد الفاتحة","Recite a surah after al-Fatiha","Baca satu surah selepas al-Fatihah","Baca satu surah setelah al-Fatihah"),
 ("اقرأ ما تيسر من القرآن في الركعتين الأوليين من كل صلاة.","Recite what is easy from the Quran in the first two rak'ahs of every prayer.","Baca apa yang mudah daripada al-Quran pada dua rakaat pertama setiap solat.","Baca apa yang mudah dari al-Quran pada dua rakaat pertama setiap salat."),
 None,("البخاري 776، مسلم 451","al-Bukhari 776, Muslim 451"))
add("p5","prayer",
 ("الركوع","Bow (ruku')","Rukuk","Rukuk"),
 ("كبّر واركع واضعًا كفيك على ركبتيك، مسويًا ظهرك برأسك، وقل الذكر ثلاثًا.","Say takbir and bow with your palms on your knees and your back level with your head, then say the dhikr three times.","Bertakbir lalu rukuk dengan meletakkan tapak tangan pada lutut, belakang sama rata dengan kepala, dan baca zikir tiga kali.","Bertakbir lalu rukuk dengan meletakkan telapak tangan di lutut, punggung sejajar dengan kepala, dan baca zikir tiga kali."),
 ("سُبْحَانَ رَبِّيَ الْعَظِيمِ","Glory to my Lord, the Most Great","Maha Suci Tuhanku Yang Maha Agung","Maha Suci Tuhanku Yang Maha Agung"),
 ("مسلم 772، أبو داود 869","Muslim 772, Abu Dawud 869"))
add("p6","prayer",
 ("الرفع من الركوع","Rise from the bow","Bangkit daripada rukuk","Bangkit dari rukuk"),
 ("ارفع من الركوع قائلًا ذكر الرفع، فإذا استويت قائمًا قل ذكر الحمد.","Rise saying the phrase of rising, and when you stand upright say the phrase of praise.","Bangun daripada rukuk sambil menyebut zikir bangkit, dan apabila tegak ucapkan zikir pujian.","Bangkit dari rukuk sambil mengucapkan zikir bangkit, dan setelah tegak ucapkan zikir pujian."),
 ("سَمِعَ اللَّهُ لِمَنْ حَمِدَهُ، رَبَّنَا وَلَكَ الْحَمْدُ",
  "Allah hears whoever praises Him. Our Lord, to You belongs all praise.",
  "Allah mendengar sesiapa yang memuji-Nya. Wahai Tuhan kami, bagi-Mu segala puji.",
  "Allah mendengar siapa yang memuji-Nya. Wahai Tuhan kami, bagi-Mu segala puji."),
 ("البخاري 689، 796","al-Bukhari 689, 796"))
add("p7","prayer",
 ("السجود الأول","The first prostration (sujud)","Sujud pertama","Sujud pertama"),
 ("كبّر واسجد على أعضائك السبعة: الجبهة مع الأنف، والكفين، والركبتين، وأطراف القدمين، وقل الذكر ثلاثًا.","Say takbir and prostrate on seven parts: the forehead with the nose, both palms, both knees and the toes of both feet, then say the dhikr three times.","Bertakbir lalu sujud pada tujuh anggota: dahi bersama hidung, kedua tapak tangan, kedua lutut dan hujung jari kaki, dan baca zikir tiga kali.","Bertakbir lalu sujud pada tujuh anggota: dahi bersama hidung, kedua telapak tangan, kedua lutut, dan ujung jari kaki, dan baca zikir tiga kali."),
 ("سُبْحَانَ رَبِّيَ الْأَعْلَى","Glory to my Lord, the Most High","Maha Suci Tuhanku Yang Maha Tinggi","Maha Suci Tuhanku Yang Maha Tinggi"),
 ("البخاري 812، مسلم 772","al-Bukhari 812, Muslim 772"))
add("p8","prayer",
 ("الجلسة بين السجدتين","Sit between the two prostrations","Duduk antara dua sujud","Duduk di antara dua sujud"),
 ("كبّر وارفع من السجود وافترش رجلك اليسرى واجلس عليها، وانصب اليمنى.","Say takbir, rise from prostration and sit on your left foot with the right foot upright.","Bertakbir, bangun daripada sujud dan duduk di atas kaki kiri dengan kaki kanan ditegakkan.","Bertakbir, bangkit dari sujud dan duduk di atas kaki kiri dengan kaki kanan ditegakkan."),
 ("رَبِّ اغْفِرْ لِي، رَبِّ اغْفِرْ لِي","My Lord, forgive me. My Lord, forgive me.","Tuhanku, ampunilah aku. Tuhanku, ampunilah aku.","Tuhanku, ampunilah aku. Tuhanku, ampunilah aku."),
 ("أبو داود 874، ابن ماجه 897","Abu Dawud 874, Ibn Majah 897"))
add("p9","prayer",
 ("السجود الثاني وإتمام الركعة","The second prostration, then complete the rak'ah","Sujud kedua dan menyempurnakan rakaat","Sujud kedua dan menyempurnakan rakaat"),
 ("كبّر واسجد السجدة الثانية كالأولى، ثم قم للركعة التالية مكبرًا، وافعل فيها كما فعلت في الأولى.","Say takbir and prostrate a second time as before, then rise for the next rak'ah saying takbir and repeat what you did in the first.","Bertakbir dan sujud kali kedua seperti yang pertama, kemudian bangun untuk rakaat berikutnya sambil bertakbir dan lakukan seperti rakaat pertama.","Bertakbir dan sujud kedua seperti yang pertama, lalu bangkit untuk rakaat berikutnya sambil bertakbir dan lakukan seperti rakaat pertama."),
 None,("البخاري 757","al-Bukhari 757"))
add("p10","prayer",
 ("التشهد والصلاة الإبراهيمية","The tashahhud and the prayer upon the Prophet ﷺ","Tahiyyat dan selawat ke atas Nabi ﷺ","Tasyahud dan selawat atas Nabi ﷺ"),
 ("اجلس للتشهد في الركعة الثانية (وفي الأخيرة)، واقرأ التشهد، وفي الأخير أتبعه بالصلاة على النبي ﷺ.","Sit for the tashahhud after the second rak'ah (and the last), recite it, and in the final sitting follow it with the prayer upon the Prophet ﷺ.","Duduk untuk tahiyyat pada rakaat kedua (dan terakhir), bacalah, dan pada duduk terakhir sambunglah dengan selawat ke atas Nabi ﷺ.","Duduk untuk tasyahud pada rakaat kedua (dan terakhir), bacalah, dan pada duduk terakhir lanjutkan dengan selawat atas Nabi ﷺ."),
 ("التَّحِيَّاتُ لِلَّهِ وَالصَّلَوَاتُ وَالطَّيِّبَاتُ، السَّلَامُ عَلَيْكَ أَيُّهَا النَّبِيُّ وَرَحْمَةُ اللَّهِ وَبَرَكَاتُهُ، السَّلَامُ عَلَيْنَا وَعَلَى عِبَادِ اللَّهِ الصَّالِحِينَ، أَشْهَدُ أَنْ لَا إِلَهَ إِلَّا اللَّهُ وَأَشْهَدُ أَنَّ مُحَمَّدًا عَبْدُهُ وَرَسُولُهُ. اللَّهُمَّ صَلِّ عَلَى مُحَمَّدٍ وَعَلَى آلِ مُحَمَّدٍ كَمَا صَلَّيْتَ عَلَى إِبْرَاهِيمَ وَعَلَى آلِ إِبْرَاهِيمَ إِنَّكَ حَمِيدٌ مَجِيدٌ، اللَّهُمَّ بَارِكْ عَلَى مُحَمَّدٍ وَعَلَى آلِ مُحَمَّدٍ كَمَا بَارَكْتَ عَلَى إِبْرَاهِيمَ وَعَلَى آلِ إِبْرَاهِيمَ إِنَّكَ حَمِيدٌ مَجِيدٌ",
  "All greetings, prayers and good things are for Allah. Peace be upon you, O Prophet, and the mercy of Allah and His blessings. Peace be upon us and upon the righteous servants of Allah. I bear witness that there is no god but Allah, and that Muhammad is His servant and messenger. O Allah, send prayers upon Muhammad and the family of Muhammad as You sent prayers upon Ibrahim and the family of Ibrahim; You are Praiseworthy and Glorious. O Allah, bless Muhammad and the family of Muhammad as You blessed Ibrahim and the family of Ibrahim; You are Praiseworthy and Glorious.",
  "Segala penghormatan, selawat dan kebaikan bagi Allah. Salam sejahtera ke atasmu wahai Nabi, rahmat Allah dan keberkatan-Nya. Salam sejahtera ke atas kami dan hamba-hamba Allah yang soleh. Aku bersaksi bahawa tiada tuhan selain Allah dan Muhammad hamba dan rasul-Nya. Ya Allah, limpahkanlah selawat ke atas Muhammad dan keluarga Muhammad sebagaimana Engkau limpahkan ke atas Ibrahim dan keluarga Ibrahim; sesungguhnya Engkau Maha Terpuji lagi Maha Mulia. Ya Allah, berkatilah Muhammad dan keluarga Muhammad sebagaimana Engkau memberkati Ibrahim dan keluarga Ibrahim; sesungguhnya Engkau Maha Terpuji lagi Maha Mulia.",
  "Segala penghormatan, selawat, dan kebaikan bagi Allah. Salam sejahtera atasmu wahai Nabi, rahmat Allah dan berkah-Nya. Salam sejahtera atas kami dan atas hamba-hamba Allah yang saleh. Aku bersaksi bahwa tiada tuhan selain Allah dan Muhammad hamba dan rasul-Nya. Ya Allah, limpahkanlah selawat atas Muhammad dan keluarga Muhammad sebagaimana Engkau limpahkan atas Ibrahim dan keluarga Ibrahim; sesungguhnya Engkau Maha Terpuji lagi Maha Mulia. Ya Allah, berkahilah Muhammad dan keluarga Muhammad sebagaimana Engkau memberkahi Ibrahim dan keluarga Ibrahim; sesungguhnya Engkau Maha Terpuji lagi Maha Mulia."),
 ("البخاري 831، 3370، مسلم 402","al-Bukhari 831, 3370, Muslim 402"))
add("p11","prayer",
 ("التسليم","The salam","Memberi salam","Mengucapkan salam"),
 ("سلّم عن يمينك ثم عن يسارك لتنتهي الصلاة.","Give the salam to your right and then to your left to end the prayer.","Memberi salam ke kanan kemudian ke kiri untuk menamatkan solat.","Ucapkan salam ke kanan kemudian ke kiri untuk mengakhiri salat."),
 ("السَّلَامُ عَلَيْكُمْ وَرَحْمَةُ اللَّهِ","Peace be upon you and the mercy of Allah","Semoga sejahtera ke atas kamu dan rahmat Allah","Semoga keselamatan atas kalian dan rahmat Allah"),
 ("مسلم 582، أبو داود 996","Muslim 582, Abu Dawud 996"))
add("p12","prayer",
 ("الأذكار بعد الصلاة","Dhikr after the prayer","Zikir selepas solat","Zikir setelah salat"),
 ("استغفر الله ثلاثًا، وقل الدعاء، ثم سبّح الله ثلاثًا وثلاثين، واحمده ثلاثًا وثلاثين، وكبّره ثلاثًا وثلاثين (يمكنك الاستعانة بالمسبحة بالتطبيق).","Say “astaghfirullah” three times and the supplication, then glorify Allah 33 times, praise Him 33 times and magnify Him 33 times (you can use the tasbih counter in the app).","Ucapkan “astaghfirullah” tiga kali dan doa berikut, kemudian bertasbih 33 kali, bertahmid 33 kali dan bertakbir 33 kali (anda boleh menggunakan tasbih digital dalam aplikasi).","Ucapkan “astaghfirullah” tiga kali dan doa berikut, lalu bertasbih 33 kali, bertahmid 33 kali, dan bertakbir 33 kali (Anda dapat memakai tasbih digital di aplikasi)."),
 ("أَسْتَغْفِرُ اللَّهَ، أَسْتَغْفِرُ اللَّهَ، أَسْتَغْفِرُ اللَّهَ. اللَّهُمَّ أَنْتَ السَّلَامُ وَمِنْكَ السَّلَامُ، تَبَارَكْتَ يَا ذَا الْجَلَالِ وَالْإِكْرَامِ",
  "I seek Allah’s forgiveness (three times). O Allah, You are Peace and from You comes peace; blessed are You, O Lord of Majesty and Honor.",
  "Aku memohon ampun kepada Allah (tiga kali). Ya Allah, Engkau Maha Sejahtera dan daripada-Mu kesejahteraan; Maha berkat Engkau wahai Pemilik keagungan dan kemuliaan.",
  "Aku memohon ampun kepada Allah (tiga kali). Ya Allah, Engkau Maha Sejahtera dan dari-Mu kesejahteraan; Maha berkah Engkau wahai Pemilik keagungan dan kemuliaan."),
 ("مسلم 591، 595","Muslim 591, 595"))

# ───────── العمرة ─────────
add("u1","umrah",
 ("الاستعداد للإحرام","Prepare for ihram","Bersiap untuk ihram","Bersiap untuk ihram"),
 ("اغتسل وتطيّب في بدنك قبل الإحرام، ويلبس الرجل إزارًا ورداءً أبيضين غير مخيطين، وتلبس المرأة ثيابها الساترة دون نقاب وقفازين.","Take a ghusl and perfume your body before ihram. Men wear two white unsewn sheets; women wear their normal modest clothes without a face veil (niqab) or gloves.","Mandi dan bewangikan badan sebelum ihram. Lelaki memakai dua helai kain putih tanpa jahitan; wanita memakai pakaian biasa yang menutup aurat tanpa purdah dan sarung tangan.","Mandi dan wangikan badan sebelum ihram. Laki-laki memakai dua lembar kain putih tanpa jahitan; perempuan memakai pakaian biasa yang menutup aurat tanpa cadar dan sarung tangan."),
 None,("البخاري 1539، 1838","al-Bukhari 1539, 1838"))
add("u2","umrah",
 ("النية والتلبية عند الميقات","Intention and talbiyah at the miqat","Niat dan talbiah di miqat","Niat dan talbiah di miqat"),
 ("عند الميقات انوِ العمرة وقل «لبيك عمرة»، ثم أكثر من التلبية إلى أن تبدأ الطواف.","At the miqat intend umrah and say “Labbayka ‘umrah”, then repeat the talbiyah often until you begin the tawaf.","Di miqat, niat umrah dan sebut “Labbaika umrah”, kemudian perbanyakkan talbiah sehingga memulakan tawaf.","Di miqat, niatkan umrah dan ucapkan “Labbaika umrah”, lalu perbanyak talbiah sampai memulai tawaf."),
 ("لَبَّيْكَ اللَّهُمَّ لَبَّيْكَ، لَبَّيْكَ لَا شَرِيكَ لَكَ لَبَّيْكَ، إِنَّ الْحَمْدَ وَالنِّعْمَةَ لَكَ وَالْمُلْكَ، لَا شَرِيكَ لَكَ",
  "Here I am, O Allah, here I am. Here I am, You have no partner, here I am. Truly all praise, favor and sovereignty are Yours. You have no partner.",
  "Aku menyahut panggilan-Mu ya Allah, aku menyahut. Aku menyahut, tiada sekutu bagi-Mu, aku menyahut. Sesungguhnya segala puji, nikmat dan kerajaan adalah milik-Mu. Tiada sekutu bagi-Mu.",
  "Aku penuhi panggilan-Mu ya Allah, aku penuhi. Aku penuhi, tiada sekutu bagi-Mu, aku penuhi. Sesungguhnya segala puji, nikmat, dan kerajaan milik-Mu. Tiada sekutu bagi-Mu."),
 ("البخاري 1549، مسلم 1184، 1232","al-Bukhari 1549, Muslim 1184, 1232"))
add("u3","umrah",
 ("محظورات الإحرام","Prohibitions of ihram","Larangan ihram","Larangan ihram"),
 ("امتنع في الإحرام عن: قص الشعر والأظافر، والطيب، وتغطية الرأس للرجل، ولبس المخيط للرجل، وصيد البر، والجماع ومقدماته، وعقد النكاح.","While in ihram avoid: cutting hair and nails, perfume, covering the head (men), sewn clothing (men), hunting land game, marital relations and what leads to it, and marriage contracts.","Ketika berihram, jauhi: memotong rambut dan kuku, wangian, menutup kepala (lelaki), pakaian berjahit (lelaki), memburu binatang darat, jimak dan pendahulunya, serta akad nikah.","Saat berihram, jauhi: memotong rambut dan kuku, wewangian, menutup kepala (laki-laki), pakaian berjahit (laki-laki), berburu hewan darat, hubungan suami istri dan pendahulunya, serta akad nikah."),
 None,("البقرة 197، البخاري 1838، مسلم 1409","Quran 2:197, al-Bukhari 1838, Muslim 1409"))
add("u4","umrah",
 ("دخول المسجد الحرام","Enter al-Masjid al-Haram","Memasuki Masjidil Haram","Memasuki Masjidil Haram"),
 ("ادخل المسجد الحرام بالرجل اليمنى وقل دعاء دخول المسجد.","Enter al-Masjid al-Haram with your right foot and say the supplication for entering a mosque.","Masuk Masjidil Haram dengan kaki kanan dan baca doa masuk masjid.","Masuki Masjidil Haram dengan kaki kanan dan baca doa masuk masjid."),
 ("اللَّهُمَّ افْتَحْ لِي أَبْوَابَ رَحْمَتِكَ","O Allah, open for me the doors of Your mercy","Ya Allah, bukakanlah untukku pintu-pintu rahmat-Mu","Ya Allah, bukakanlah untukku pintu-pintu rahmat-Mu"),
 ("مسلم 713","Muslim 713"))
add("u5","umrah",
 ("الطواف سبعة أشواط","Tawaf: seven circuits","Tawaf tujuh pusingan","Tawaf tujuh putaran"),
 ("ابدأ من الحجر الأسود، فاستلمه أو أشر إليه وكبّر، واجعل الكعبة عن يسارك، وطف سبعة أشواط. يضطبع الرجل ويرمل في الثلاثة الأولى. وبين الركن اليماني والحجر الأسود قل الدعاء.","Start at the Black Stone: touch it or point to it and say takbir, keep the Kaaba on your left and complete seven circuits. Men uncover the right shoulder (idtiba') and walk briskly (ramal) in the first three. Between the Yemeni Corner and the Black Stone say the supplication.","Mulakan di Hajar Aswad: sentuh atau isyaratkan kepadanya dan bertakbir, Kaabah di sebelah kiri anda, dan lengkapkan tujuh pusingan. Lelaki membuka bahu kanan (idtiba') dan berjalan pantas (raml) pada tiga pusingan pertama. Antara Rukun Yamani dan Hajar Aswad baca doa.","Mulailah dari Hajar Aswad: sentuh atau berisyaratlah kepadanya dan bertakbir, Kakbah di sebelah kiri Anda, dan lengkapi tujuh putaran. Laki-laki membuka bahu kanan (idtiba') dan berjalan cepat (raml) pada tiga putaran pertama. Antara Rukun Yamani dan Hajar Aswad baca doa."),
 ("رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً وَفِي الْآخِرَةِ حَسَنَةً وَقِنَا عَذَابَ النَّارِ",
  "Our Lord, give us good in this world and good in the Hereafter, and protect us from the torment of the Fire.",
  "Wahai Tuhan kami, berilah kami kebaikan di dunia dan kebaikan di akhirat dan peliharalah kami daripada azab neraka.",
  "Wahai Tuhan kami, berilah kami kebaikan di dunia dan kebaikan di akhirat dan lindungilah kami dari azab neraka."),
 ("مسلم 1218، أبو داود 1892","Muslim 1218, Abu Dawud 1892"))
add("u6","umrah",
 ("ركعتا الطواف","Two rak'ahs after tawaf","Dua rakaat selepas tawaf","Dua rakaat setelah tawaf"),
 ("صلِّ ركعتين خلف مقام إبراهيم إن تيسر وإلا ففي أي موضع بالمسجد، تقرأ في الأولى «الكافرون» وفي الثانية «الإخلاص».","Pray two rak'ahs behind the Station of Ibrahim if possible, otherwise anywhere in the mosque, reciting al-Kafirun in the first and al-Ikhlas in the second.","Solat dua rakaat di belakang Maqam Ibrahim jika mudah, jika tidak di mana-mana bahagian masjid, membaca al-Kafirun pada rakaat pertama dan al-Ikhlas pada rakaat kedua.","Salat dua rakaat di belakang Maqam Ibrahim jika memungkinkan, jika tidak di mana saja di masjid, membaca al-Kafirun pada rakaat pertama dan al-Ikhlas pada rakaat kedua."),
 ("وَاتَّخِذُوا مِنْ مَقَامِ إِبْرَاهِيمَ مُصَلًّى","And take the Station of Ibrahim as a place of prayer","Dan jadikanlah Maqam Ibrahim tempat solat","Dan jadikanlah Maqam Ibrahim tempat salat"),
 ("مسلم 1218، البقرة 125","Muslim 1218, Quran 2:125"))
add("u7","umrah",
 ("شرب ماء زمزم","Drink Zamzam water","Minum air Zamzam","Minum air Zamzam"),
 ("اشرب من ماء زمزم وادعُ الله بما شئت من خيري الدنيا والآخرة.","Drink from Zamzam and ask Allah for whatever good you wish in this world and the next.","Minumlah air Zamzam dan berdoalah kepada Allah untuk kebaikan dunia dan akhirat.","Minumlah air Zamzam dan berdoalah kepada Allah untuk kebaikan dunia dan akhirat."),
 None,("ابن ماجه 3062","Ibn Majah 3062"))
add("u8","umrah",
 ("السعي بين الصفا والمروة","Sa'i between Safa and Marwa","Saie antara Safa dan Marwah","Sai antara Safa dan Marwah"),
 ("اصعد الصفا وقل الذكر مستقبلًا القبلة، ثم امشِ إلى المروة (شوط)، ثم منها إلى الصفا (شوط)، حتى تتم سبعة أشواط تنتهي بالمروة. ويسعى الرجل بين العلمين الأخضرين.","Climb Safa, face the qibla and say the dhikr, then walk to Marwa (one lap) and back to Safa (second lap), until you complete seven laps ending at Marwa. Men jog between the two green markers.","Naik ke Safa, mengadap kiblat dan baca zikir, kemudian berjalan ke Marwah (satu pusingan) dan kembali ke Safa (pusingan kedua), sehingga tujuh pusingan berakhir di Marwah. Lelaki berlari-lari anak di antara dua tanda hijau.","Naiklah ke Safa, menghadap kiblat dan baca zikir, lalu berjalan ke Marwah (satu putaran) dan kembali ke Safa (putaran kedua), sampai tujuh putaran berakhir di Marwah. Laki-laki berlari kecil di antara dua tanda hijau."),
 ("لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ، لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ، أَنْجَزَ وَعْدَهُ، وَنَصَرَ عَبْدَهُ، وَهَزَمَ الْأَحْزَابَ وَحْدَهُ",
  "There is no god but Allah alone, with no partner. His is the dominion and His is the praise, and He is able to do all things. There is no god but Allah alone; He fulfilled His promise, supported His servant and defeated the confederates alone.",
  "Tiada tuhan selain Allah yang Esa, tiada sekutu bagi-Nya. Milik-Nya kerajaan dan segala puji, dan Dia Maha Berkuasa atas segala sesuatu. Tiada tuhan selain Allah yang Esa, Dia menunaikan janji-Nya, menolong hamba-Nya dan mengalahkan tentera bersekutu seorang diri.",
  "Tiada tuhan selain Allah Yang Esa, tiada sekutu bagi-Nya. Milik-Nya kerajaan dan segala puji, dan Dia Mahakuasa atas segala sesuatu. Tiada tuhan selain Allah Yang Esa, Dia menepati janji-Nya, menolong hamba-Nya, dan mengalahkan pasukan sekutu sendirian."),
 ("مسلم 1218، البقرة 158","Muslim 1218, Quran 2:158"))
add("u9","umrah",
 ("الحلق أو التقصير","Shave or trim the hair","Bercukur atau menggunting rambut","Mencukur atau memotong rambut"),
 ("احلق رأسك أو قصّر شعره (والحلق أفضل للرجل)، وتقصّر المرأة قدر أنملة. وبهذا تنتهي العمرة ويحل لك كل ما حرم بالإحرام.","Shave your head or trim your hair (shaving is better for men); women trim about a fingertip’s length. The umrah is now complete and everything forbidden by ihram becomes lawful.","Cukur kepala atau gunting rambut (bercukur lebih afdal bagi lelaki); wanita memotong sekadar hujung jari. Dengan itu umrah selesai dan semua larangan ihram dihalalkan.","Cukur kepala atau potong rambut (mencukur lebih utama bagi laki-laki); perempuan memotong sekitar seujung jari. Dengan itu umrah selesai dan semua larangan ihram menjadi halal."),
 None,("البخاري 1727، مسلم 1303، الفتح 27","al-Bukhari 1727, Muslim 1303, Quran 48:27"))

# ───────── الحج ─────────
add("h1","hajj",
 ("أنواع النسك","Types of hajj","Jenis-jenis haji","Jenis-jenis haji"),
 ("التمتع: عمرة ثم حج في عام واحد مع الهدي، والقِران: إحرام بالحج والعمرة معًا، والإفراد: حج فقط. والتمتع أفضلها.","Tamattu': umrah then hajj in the same season, with a sacrificial animal. Qiran: ihram for hajj and umrah together. Ifrad: hajj only. Tamattu' is the best of them.","Tamattuk: umrah kemudian haji dalam musim yang sama dengan hadyu. Qiran: ihram haji dan umrah serentak. Ifrad: haji sahaja. Tamattuk paling afdal.","Tamattu': umrah lalu haji dalam satu musim dengan hadyu. Qiran: ihram haji dan umrah sekaligus. Ifrad: haji saja. Tamattu' paling utama."),
 None,("البخاري 1562، مسلم 1211","al-Bukhari 1562, Muslim 1211"))
add("h2","hajj",
 ("يوم التروية (٨ ذو الحجة)","The Day of Tarwiyah (8 Dhul-Hijjah)","Hari Tarwiyah (8 Zulhijjah)","Hari Tarwiyah (8 Zulhijah)"),
 ("أحرم بالحج من مكان إقامتك (للمتمتع)، وأكثر من التلبية، وتوجه إلى منى وصلِّ بها الظهر والعصر والمغرب والعشاء والفجر، تقصر الرباعية دون جمع.","Enter ihram for hajj from where you are staying (if performing tamattu'), repeat the talbiyah, go to Mina and pray Dhuhr, Asr, Maghrib, Isha and Fajr there, shortening the four-rak'ah prayers without combining.","Berihram untuk haji dari tempat penginapan (bagi tamattuk), perbanyak talbiah, menuju Mina dan solat Zuhur, Asar, Maghrib, Isyak dan Subuh di sana, qasar solat empat rakaat tanpa jamak.","Berihram untuk haji dari tempat menginap (bagi tamattu'), perbanyak talbiah, menuju Mina dan salat Zuhur, Asar, Magrib, Isya, dan Subuh di sana, mengqasar salat empat rakaat tanpa menjamak."),
 None,("مسلم 1218","Muslim 1218"))
add("h3","hajj",
 ("يوم عرفة (٩ ذو الحجة)","The Day of Arafah (9 Dhul-Hijjah)","Hari Arafah (9 Zulhijjah)","Hari Arafah (9 Zulhijah)"),
 ("بعد طلوع الشمس سِر إلى عرفة، وصلِّ الظهر والعصر جمعًا وقصرًا وقت الظهر، ثم قف بعرفة مستقبلًا القبلة رافعًا يديك بالدعاء إلى غروب الشمس. الحج عرفة، ومن فاته الوقوف فاته الحج.","After sunrise go to Arafah and pray Dhuhr and Asr combined and shortened at Dhuhr time, then stand at Arafah facing the qibla, hands raised in supplication, until sunset. Hajj is Arafah; whoever misses the standing misses hajj.","Selepas matahari terbit menuju Arafah dan solat Zuhur dan Asar jamak qasar pada waktu Zuhur, kemudian wukuf di Arafah mengadap kiblat sambil mengangkat tangan berdoa hingga matahari terbenam. Haji itu Arafah; sesiapa terlepas wukuf, terlepaslah hajinya.","Setelah matahari terbit menuju Arafah dan salat Zuhur dan Asar jamak qasar pada waktu Zuhur, lalu wukuf di Arafah menghadap kiblat sambil mengangkat tangan berdoa hingga matahari terbenam. Haji itu Arafah; siapa yang terlewat wukuf, terlewat hajinya."),
 ("لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ",
  "There is no god but Allah alone, with no partner. His is the dominion and His is the praise, and He is able to do all things.",
  "Tiada tuhan selain Allah yang Esa, tiada sekutu bagi-Nya. Milik-Nya kerajaan dan segala puji, dan Dia Maha Berkuasa atas segala sesuatu.",
  "Tiada tuhan selain Allah Yang Esa, tiada sekutu bagi-Nya. Milik-Nya kerajaan dan segala puji, dan Dia Mahakuasa atas segala sesuatu."),
 ("مسلم 1218، الترمذي 3585، أبو داود 1949","Muslim 1218, al-Tirmidhi 3585, Abu Dawud 1949"))
add("h4","hajj",
 ("النفرة إلى مزدلفة","Depart for Muzdalifah","Berangkat ke Muzdalifah","Berangkat ke Muzdalifah"),
 ("بعد غروب الشمس انفر من عرفة بسكينة إلى مزدلفة، وصلِّ بها المغرب والعشاء جمعًا، المغرب ثلاثًا والعشاء ركعتين.","After sunset leave Arafah calmly for Muzdalifah and pray Maghrib and Isha combined there: three rak'ahs for Maghrib and two for Isha.","Selepas matahari terbenam bertolak dari Arafah dengan tenang ke Muzdalifah, dan solat Maghrib dan Isyak jamak di sana: tiga rakaat Maghrib dan dua rakaat Isyak.","Setelah matahari terbenam berangkat dari Arafah dengan tenang ke Muzdalifah, dan salat Magrib dan Isya jamak di sana: tiga rakaat Magrib dan dua rakaat Isya."),
 None,("مسلم 1218","Muslim 1218"))
add("h5","hajj",
 ("المبيت بمزدلفة","Spend the night at Muzdalifah","Bermalam di Muzdalifah","Bermalam di Muzdalifah"),
 ("بِت بمزدلفة وصلِّ الفجر في أول وقته، ثم قف عند المشعر الحرام بالذكر والدعاء حتى يسفر الفجر. ويجوز للضعفة والنساء الدفع بعد منتصف الليل.","Spend the night at Muzdalifah and pray Fajr at its earliest time, then stand at al-Mash'ar al-Haram in dhikr and supplication until the sky brightens. The weak and women may leave after midnight.","Bermalam di Muzdalifah dan solat Subuh pada awal waktu, kemudian berhenti di al-Masy'ar al-Haram berzikir dan berdoa hingga langit cerah. Golongan lemah dan wanita boleh bertolak selepas tengah malam.","Bermalam di Muzdalifah dan salat Subuh pada awal waktu, lalu berhenti di al-Masy'ar al-Haram berzikir dan berdoa hingga langit terang. Orang lemah dan perempuan boleh berangkat setelah tengah malam."),
 ("فَإِذَا أَفَضْتُمْ مِنْ عَرَفَاتٍ فَاذْكُرُوا اللَّهَ عِنْدَ الْمَشْعَرِ الْحَرَامِ","When you depart from Arafat, remember Allah at al-Mash'ar al-Haram","Apabila kamu bertolak dari Arafah, sebutlah nama Allah di al-Masy'ar al-Haram","Apabila kamu bertolak dari Arafah, berzikirlah kepada Allah di al-Masy'ar al-Haram"),
 ("مسلم 1218، البخاري 1679، البقرة 198","Muslim 1218, al-Bukhari 1679, Quran 2:198"))
add("h6","hajj",
 ("يوم النحر (١٠ ذو الحجة): رمي جمرة العقبة","The Day of Sacrifice (10 Dhul-Hijjah): stone Jamrat al-Aqaba","Hari Nahar (10 Zulhijjah): melontar Jamrah Aqabah","Hari Kurban (10 Zulhijah): melontar Jamrah Aqabah"),
 ("سِر إلى منى والتقط سبع حصيات، وارمِ جمرة العقبة الكبرى وحدها بسبع حصيات متعاقبات تكبّر مع كل حصاة، ثم اقطع التلبية.","Go to Mina, collect seven pebbles and stone Jamrat al-Aqaba alone with seven successive pebbles, saying takbir with each one, then stop the talbiyah.","Menuju Mina, kutip tujuh biji batu kecil dan lontar Jamrah Aqabah sahaja dengan tujuh batu berturut-turut sambil bertakbir pada setiap batu, kemudian hentikan talbiah.","Menuju Mina, ambil tujuh butir kerikil dan lempar Jamrah Aqabah saja dengan tujuh kerikil berturut-turut sambil bertakbir pada tiap kerikil, lalu hentikan talbiah."),
 ("اللَّهُ أَكْبَرُ","Allah is the Greatest","Allah Maha Besar","Allah Maha Besar"),
 ("مسلم 1218، 1299","Muslim 1218, 1299"))
add("h7","hajj",
 ("الذبح (الهدي)","The sacrifice (hady)","Sembelihan hadyu","Penyembelihan hadyu"),
 ("اذبح الهدي (للمتمتع والقارن) وكل منه وأطعم الفقراء. ومن لم يجد صام ثلاثة أيام في الحج وسبعة إذا رجع.","Slaughter the sacrificial animal (for the one doing tamattu' or qiran), eat from it and feed the poor. Whoever cannot afford it fasts three days during hajj and seven when he returns.","Sembelih hadyu (bagi tamattuk dan qiran), makan sebahagiannya dan beri makan fakir miskin. Sesiapa yang tidak mampu berpuasa tiga hari semasa haji dan tujuh hari apabila pulang.","Sembelih hadyu (bagi tamattu' dan qiran), makan sebagiannya dan beri makan fakir miskin. Siapa yang tidak mampu berpuasa tiga hari saat haji dan tujuh hari setelah pulang."),
 ("بِسْمِ اللَّهِ وَاللَّهُ أَكْبَرُ","In the name of Allah, and Allah is the Greatest","Dengan nama Allah dan Allah Maha Besar","Dengan nama Allah dan Allah Maha Besar"),
 ("البقرة 196، أبو داود 2795","Quran 2:196, Abu Dawud 2795"))
add("h8","hajj",
 ("الحلق أو التقصير (التحلل الأول)","Shave or trim (first release)","Bercukur atau menggunting (tahalul pertama)","Mencukur atau memotong (tahalul pertama)"),
 ("احلق رأسك أو قصّر، والحلق أفضل. فيحل لك كل شيء إلا النساء، وهذا التحلل الأول.","Shave or trim your hair; shaving is better. Everything becomes lawful for you except marital relations; this is the first release.","Cukur atau gunting rambut; bercukur lebih afdal. Semua larangan dihalalkan kecuali jimak; inilah tahalul pertama.","Cukur atau potong rambut; mencukur lebih utama. Semua larangan menjadi halal kecuali hubungan suami istri; inilah tahalul pertama."),
 None,("البخاري 1727، مسلم 1305","al-Bukhari 1727, Muslim 1305"))
add("h9","hajj",
 ("طواف الإفاضة والسعي","Tawaf al-Ifadah and sa'i","Tawaf Ifadah dan saie","Tawaf Ifadah dan sai"),
 ("اذهب إلى مكة وطف طواف الإفاضة سبعة أشواط، وصلِّ ركعتيه، ثم اسعَ بين الصفا والمروة (للمتمتع، وللقارن والمفرد إن لم يسعيا بعد طواف القدوم). وبه يحل لك كل شيء حتى النساء (التحلل الثاني).","Go to Makkah and perform tawaf al-Ifadah, seven circuits, with its two rak'ahs, then do sa'i between Safa and Marwa (for the one doing tamattu', and for qiran or ifrad if they have not done sa'i after the arrival tawaf). Everything becomes lawful, including marital relations (second release).","Pergi ke Makkah dan lakukan tawaf ifadah tujuh pusingan serta dua rakaatnya, kemudian saie antara Safa dan Marwah (bagi tamattuk, dan bagi qiran atau ifrad jika belum bersaie selepas tawaf qudum). Semuanya dihalalkan termasuk jimak (tahalul kedua).","Pergi ke Mekah dan lakukan tawaf ifadah tujuh putaran beserta dua rakaatnya, lalu sai antara Safa dan Marwah (bagi tamattu', dan bagi qiran atau ifrad jika belum bersai setelah tawaf kudum). Semuanya menjadi halal termasuk hubungan suami istri (tahalul kedua)."),
 None,("الحج 29، مسلم 1218","Quran 22:29, Muslim 1218"))
add("h10","hajj",
 ("أيام التشريق: المبيت ورمي الجمرات","The days of Tashriq: stay at Mina and stone the jamarat","Hari Tasyriq: bermalam di Mina dan melontar jamrah","Hari Tasyrik: bermalam di Mina dan melempar jumrah"),
 ("بِت بمنى ليالي ١١ و١٢ (و١٣ لمن تأخر)، وارمِ الجمرات الثلاث كل يوم بعد الزوال بسبع حصيات لكل جمرة: الصغرى ثم الوسطى ثم الكبرى، مكبّرًا. وبعد الصغرى والوسطى قف مستقبلًا القبلة وادعُ. ومن تعجّل في يومين فلا إثم عليه إن خرج قبل الغروب.","Stay at Mina the nights of the 11th and 12th (and the 13th if you stay on), and stone the three jamarat each day after midday with seven pebbles each: the small, then the middle, then the large, saying takbir. After the small and the middle one stand facing the qibla and supplicate. Whoever hurries in two days is not sinful if he leaves before sunset.","Bermalam di Mina pada malam 11 dan 12 (dan 13 bagi yang menangguh), dan lontar tiga jamrah setiap hari selepas gelincir matahari dengan tujuh batu bagi setiap jamrah: ula, wusta kemudian aqabah, sambil bertakbir. Selepas ula dan wusta berhenti mengadap kiblat dan berdoa. Sesiapa yang bersegera dalam dua hari tidak berdosa jika keluar sebelum matahari terbenam.","Bermalam di Mina pada malam 11 dan 12 (dan 13 bagi yang menunda), dan lempar tiga jumrah setiap hari setelah tergelincir matahari dengan tujuh kerikil untuk setiap jumrah: ula, wusta, lalu aqabah, sambil bertakbir. Setelah ula dan wusta berhenti menghadap kiblat dan berdoa. Siapa yang bersegera dalam dua hari tidak berdosa jika keluar sebelum matahari terbenam."),
 None,("البخاري 1751، البقرة 203","al-Bukhari 1751, Quran 2:203"))
add("h11","hajj",
 ("طواف الوداع","The farewell tawaf","Tawaf wada'","Tawaf wada'"),
 ("إذا أردت السفر من مكة فاجعل آخر عهدك بالبيت طواف الوداع، ويسقط عن الحائض والنفساء.","When you are ready to leave Makkah make your last act at the House the farewell tawaf. It is waived for a woman in menstruation or postnatal bleeding.","Apabila hendak meninggalkan Makkah, jadikan tawaf wada' amalan terakhir di Baitullah. Tawaf ini gugur bagi wanita haid dan nifas.","Apabila hendak meninggalkan Mekah, jadikan tawaf wada' amalan terakhir di Baitullah. Tawaf ini gugur bagi perempuan haid dan nifas."),
 None,("مسلم 1327، البخاري 1755","Muslim 1327, al-Bukhari 1755"))

ids = [s[0] for s in S]
assert len(ids) == len(set(ids))
out_steps = []
for i, sec, t, b, dua, ref in S:
    assert sec in SECTIONS and len(t) == 4 and len(b) == 4 and all(x.strip() for x in t + b), i
    assert dua is None or (len(dua) == 4 and all(x.strip() for x in dua)), i
    step = {"id": i, "sec": sec, "t": dict(zip(["ar", "en", "ms", "id"], t)), "b": dict(zip(["ar", "en", "ms", "id"], b)),
            "ref": {"ar": ref[0], "en": ref[1]}}
    if dua:
        step["dua"] = {"ar": dua[0], "t": dict(zip(["en", "ms", "id"], dua[1:]))}
    out_steps.append(step)
out = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "guide", "guide.json")
with open(out, "w", encoding="utf-8") as f:
    json.dump({"v": 1, "sections": SECTIONS, "steps": out_steps}, f, ensure_ascii=False, indent=0)
print("ok", len(out_steps), {s: sum(1 for x in S if x[1] == s) for s in SECTIONS}, os.path.getsize(out))
