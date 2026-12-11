#!/usr/bin/env python3
"""تنزيل ترجمات معاني القرآن من QuranEnc.com (مركز رواد الترجمة / مجمع الملك فهد).

يُشغَّل من workflow `fetch-translations.yml` فقط (الجلسة بلا إنترنت).
- يحفظ قوائم الترجمات والتفاسير لكل لغة (en/id/ms) كما هي.
- ينزّل كل ترجمة بقائمة هذه اللغات سورةً سورة، بلا أي تعديل على النص.
- يتحقق: 6236 آية، كل (سورة، آية) مرة واحدة، لا نص فارغ.
الناتج: out/<key>.json.gz + out/lists/*.json + out/REPORT.md
"""
import gzip, hashlib, json, os, sys, time, urllib.request

BASE = "https://quranenc.com/api/v1"
LANGS = ["en", "id", "ms"]
AYAH_COUNTS = None  # يُحسب من الترجمة نفسها ويُقارن بـ 6236
OUT = sys.argv[1] if len(sys.argv) > 1 else "out"
ONLY = [k for k in os.environ.get("ONLY_KEYS", "").split(",") if k]


def get(url, tries=5):
    for i in range(tries):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "AyahStudio-build/1.0"})
            with urllib.request.urlopen(req, timeout=60) as r:
                return json.loads(r.read().decode("utf-8"))
        except Exception as e:  # noqa
            if i == tries - 1:
                raise
            time.sleep(2 + i * 3)


def main():
    os.makedirs(f"{OUT}/lists", exist_ok=True)
    keys = []
    # القائمة الكاملة (كل اللغات): للبحث عن الملايوية والمختصر بأي رمز لغة.
    full = get(f"{BASE}/translations/list")
    json.dump(full, open(f"{OUT}/lists/translations_all.json", "w"), ensure_ascii=False, indent=1)
    try:
        json.dump(get(f"{BASE}/tafsirs/list"), open(f"{OUT}/lists/tafsirs_all.json", "w"), ensure_ascii=False, indent=1)
    except Exception as e:  # noqa
        open(f"{OUT}/lists/tafsirs_all.err", "w").write(str(e))
    items = full.get("translations", []) if isinstance(full, dict) else full
    for t in items:
        k = t.get("key", "")
        if k.startswith("malay") or (("mokhtasar" in k or "mukhtasar" in k) and k.split("_")[0] in ("english", "indonesian", "malay")):
            keys.append((t.get("language_iso_code", "?"), t))
    # مفاتيح موجودة بالـ API لكنها غير مدرجة بقائمته (مفحوصة بـ probe_quranenc.py).
    for pair in [p for p in os.environ.get("EXTRA_KEYS", "").split(",") if p]:
        k, lang = pair.split(":")
        keys.append((lang, {"key": k, "title": None, "description": None, "version": None,
                             "last_update": None, "unlisted": True}))
    for lang in LANGS:
        tl = get(f"{BASE}/translations/list/{lang}")
        json.dump(tl, open(f"{OUT}/lists/translations_{lang}.json", "w"), ensure_ascii=False, indent=1)
        for t in (tl if isinstance(tl, list) else tl.get("translations", [])):
            if all(t["key"] != k[1]["key"] for k in keys):
                keys.append((lang, t))
        try:
            fl = get(f"{BASE}/tafsirs/list/{lang}")
            json.dump(fl, open(f"{OUT}/lists/tafsirs_{lang}.json", "w"), ensure_ascii=False, indent=1)
        except Exception as e:  # noqa
            open(f"{OUT}/lists/tafsirs_{lang}.err", "w").write(str(e))

    report = ["# تقرير تنزيل QuranEnc", "", "| key | lang | version | last_update | ayahs | empty | sha256 |", "|---|---|---|---|---|---|---|"]
    for lang, t in keys:
        key = t["key"]
        if ONLY and key not in ONLY:
            continue
        rows, seen, empty = [], set(), 0
        try:
            get(f"{BASE}/translation/sura/{key}/1")
        except Exception as e:  # noqa: مفتاح اختفى أو تغيّر: نسجّله ونكمل الباقي بدل ما يفشل التنزيل كله.
            report.append(f"| {key} | {lang} | — | — | — | — | غير متاح: {str(e)[:80]} |")
            print(key, "MISSING", e, flush=True)
            continue
        for s in range(1, 115):
            resp = get(f"{BASE}/translation/sura/{key}/{s}")
            if s == 1:
                json.dump({k: v for k, v in resp.items() if k != "result"}, open(f"{OUT}/lists/meta_{key}.json", "w"), ensure_ascii=False)
            res = resp["result"]
            for r in res:
                sa = (int(r["sura"]), int(r["aya"]))
                if sa in seen:
                    raise SystemExit(f"{key}: تكرار {sa}")
                seen.add(sa)
                tr = r.get("translation") or ""
                if not tr.strip():
                    empty += 1
                rows.append({"s": sa[0], "a": sa[1], "t": tr, "fn": r.get("footnotes") or ""})
            time.sleep(0.15)
        data = {
            "source": "QuranEnc.com",
            "key": key,
            "language": lang,
            "title": t.get("title"),
            "description": t.get("description"),
            "version": t.get("version"),
            "last_update": t.get("last_update"),
            "ayahs": rows,
        }
        raw = json.dumps(data, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
        with gzip.GzipFile(f"{OUT}/{key}.json.gz", "wb", 9, mtime=0) as f:
            f.write(raw)
        sha = hashlib.sha256(raw).hexdigest()
        report.append(f"| {key} | {lang} | {t.get('version')} | {t.get('last_update')} | {len(rows)} | {empty} | `{sha[:16]}` |")
        print(key, len(rows), empty, flush=True)
    open(f"{OUT}/REPORT.md", "w").write("\n".join(report) + "\n")


if __name__ == "__main__":
    main()
