#!/usr/bin/env python3
"""أسماء السور بالحروف اللاتينية (النقحرة الشائعة مثل Al-Baqarah) ومعانيها لكل لغة،
من Quran.com API (v4). أسماء السور أعلام، فهذه بيانات وصفية لا ترجمة قرآنية.
الناتج: <out>/surah_names_<lang>.json"""
import json, os, sys, urllib.request
OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
for lang in ["en", "id", "ms"]:
    for url in [f"https://api.quran.com/api/v4/chapters?language={lang}",
                f"https://api.qurancdn.com/api/qdc/chapters?language={lang}"]:
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "AyahStudio-build/1.0"})
            with urllib.request.urlopen(req, timeout=60) as r:
                d = json.loads(r.read().decode("utf-8"))
            ch = d["chapters"]
            assert len(ch) == 114
            json.dump([{"n": c["id"], "simple": c["name_simple"], "complex": c.get("name_complex"),
                        "meaning": (c.get("translated_name") or {}).get("name"),
                        "meaningLang": (c.get("translated_name") or {}).get("language_name")} for c in ch],
                      open(f"{OUT}/surah_names_{lang}.json", "w"), ensure_ascii=False, indent=0)
            print(lang, "ok", url)
            break
        except Exception as e:  # noqa
            print(lang, "fail", url, e)
