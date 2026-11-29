#!/usr/bin/env python3
"""يبني ملفات الترجمة المضمّنة بالتطبيق من ملفات QuranEnc الخام (فرع translation-data).

الاستعمال: python3 tool/translations/build_assets.py <مجلد الخام> assets/quran/translations
- لا يغيّر أي حرف من نص الترجمة (نسخ حرفي)؛ يعيد الترتيب فقط إلى ترتيب المصحف.
- يتحقق: 6236 آية، نفس (سورة، آية) الموجودة بـ assets/quran/quran_data.json.gz بالضبط،
  ولا نص فارغ، ويكتب بصمة SHA-256 للنصوص لكل ملف بـ manifest.json.
"""
import gzip, hashlib, json, sys

SRC, DST = sys.argv[1], sys.argv[2]
SELECTED = [
    # (المفتاح، اللغة، النوع، المترجم/الجهة، اسم التفسير أو None)
    ("english_saheeh", "en", "ayah", "Saheeh International — Noor International Center", None),
    ("indonesian_affairs", "id", "ayah", "Kementerian Agama Republik Indonesia (Kemenag)", None),
    ("malay_basumayyah", "ms", "ayah", "Sheikh Abdullah Muhammad Basmeih (Tafsir Pimpinan Ar-Rahman)", None),
    ("english_mokhtasar", "en", "tafsir", "Markaz Tafsir li-d-Dirasat al-Qur’aniyyah", "Al-Mukhtasar fi Tafsir al-Qur’an al-Karim"),
    ("indonesian_mokhtasar", "id", "tafsir", "Markaz Tafsir li-d-Dirasat al-Qur’aniyyah", "Al-Mukhtaṣar fī Tafsīr Al-Qur’ān Al-Karīm"),
]

quran = json.load(gzip.open("assets/quran/quran_data.json.gz"))
order = [(a["s"], a["a"]) for a in quran["ayahs"]]
assert len(order) == 6236
manifest = []
for key, lang, kind, by, tafsir_name in SELECTED:
    raw = json.load(gzip.open(f"{SRC}/{key}.json.gz"))
    by_ref = {}
    for r in raw["ayahs"]:
        ref = (r["s"], r["a"])
        assert ref not in by_ref, (key, ref)
        by_ref[ref] = r
    assert set(by_ref) == set(order), f"{key}: الآيات لا تطابق المصحف"
    texts = [by_ref[ref]["t"] for ref in order]
    assert all(t.strip() for t in texts), f"{key}: نص فارغ"
    fns = {str(i): by_ref[ref]["fn"] for i, ref in enumerate(order) if by_ref[ref]["fn"]}
    sha = hashlib.sha256("\n".join(texts).encode("utf-8")).hexdigest()
    out = {
        "key": key,
        "lang": lang,
        "kind": kind,
        "by": by,
        "tafsirName": tafsir_name,
        "source": "QuranEnc.com",
        "url": f"https://quranenc.com/en/browse/{key}",
        "version": raw.get("version"),
        "sha256": sha,
        "t": texts,
        "fn": fns,
    }
    data = json.dumps(out, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    with gzip.GzipFile(f"{DST}/{key}.json.gz", "wb", 9, mtime=0) as f:
        f.write(data)
    manifest.append({k: out[k] for k in ("key", "lang", "kind", "by", "tafsirName", "source", "url", "version", "sha256")}
                    | {"ayahs": len(texts), "footnotes": len(fns)})
    print(key, len(texts), len(fns), sha[:16])
json.dump(manifest, open(f"{DST}/manifest.json", "w"), ensure_ascii=False, indent=1)
