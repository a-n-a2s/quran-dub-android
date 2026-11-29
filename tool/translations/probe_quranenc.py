#!/usr/bin/env python3
"""فحص مفاتيح QuranEnc غير الموجودة بالقائمة (الملايوية، المختصر) وتفسير السعدي."""
import json, os, sys, urllib.request
BASE = "https://quranenc.com/api/v1"
OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
res = {}
def get(url):
    try:
        req = urllib.request.Request(url, headers={"User-Agent": "AyahStudio-build/1.0"})
        with urllib.request.urlopen(req, timeout=60) as r:
            return r.status, r.read().decode("utf-8")[:4000]
    except Exception as e:
        return "ERR", str(e)[:400]
for k in ["malay_basumayyah", "malay_abdullah", "malay_basmeih", "english_mokhtasar", "indonesian_mokhtasar",
          "malay_mokhtasar", "english_mukhtasar", "indonesian_mukhtasar"]:
    res["tr:" + k] = get(f"{BASE}/translation/aya/{k}/1/1")
for k in ["indonesian_saadi", "english_mokhtasar", "indonesian_mokhtasar", "malay_mokhtasar"]:
    res["tf:" + k] = get(f"{BASE}/tafsir/aya/{k}/2/255")
    res["tft:" + k] = get(f"{BASE}/tafsir/types/{k}")
res["list_ms_loc"] = get(f"{BASE}/translations/list/ms?localization=ms")
res["lang_list"] = get("https://quranenc.com/api/v1/languages")
json.dump(res, open(f"{OUT}/PROBE.json", "w"), ensure_ascii=False, indent=1)
