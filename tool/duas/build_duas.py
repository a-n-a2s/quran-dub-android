#!/usr/bin/env python3
"""يولّد assets/duas/duas.json (أدعية «حصن المسلم» بأربع لغات + أدعية قرآنية).

لا يُكتب أي نص ديني بيد المطوّر: كل نص منسوخ حرفيًا من مصدره:

* العربية والإنجليزية والملايو والإندونيسية ومصادر الأحاديث:
  قاعدة بيانات «حصن المسلم» (adiman-dev/Hisnul-Muslim، ملف
  hisnul-muslim-en-ms-in.sql). الإنجليزية من khalid-hussain/HisnulMuslim،
  والملايو من ترجمة IslamHouse الرسمية (Perisai Muslim)، والإندونيسية من
  ترجمة «Hisnul Muslim: Kumpulan Doa dan Dzikir» (IslamHouse/Pustaka).
* التشكيل العربي الرسمي وعدد التكرار: الواجهة البرمجية لموقع hisnmuslim.com
  (نسخة JSON: wafaaelmaandy/Hisn-Muslim-Json). يُستبدل النص العربي بنص الواجهة
  البرمجية فقط حين يتطابق مع نص القاعدة بعد حذف التشكيل (أي لا يتغير الحرف).
* عناوين الخانات العربية: rn0x/hisn_almuslim_json.
* الأدعية القرآنية: آيات كاملة من assets/quran/quran_data.json.gz، وترجماتها
  من ملفات QuranEnc الموجودة أصلًا بالتطبيق (ممنوع كتابة أي ترجمة آية).

الاستعمال:
  python3 tool/duas/build_duas.py --sql X.sql --api husn_en.json \
      --titles hisn_almuslim.json --repo .
"""
import argparse
import gzip
import json
import re
import sqlite3
import unicodedata

# ───────────── الخانات: معرّفات مجموعات حصن المسلم (1..132) ─────────────
# المجموعة 27 (أذكار الصباح والمساء) لها بطاقتها الخاصة بالرئيسية فلا تتكرر.
CATEGORIES = [
    ("prayer", "mosque", [16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 32, 33, 42]),
    ("adhan", "call", [12, 13, 14, 15]),
    ("wudu", "water", [6, 7, 8, 9]),
    ("istikhara", "compass", [26]),
    ("hajj", "kaaba", [68, 73, 74, 75, 115, 116, 117, 118, 119, 120, 121]),
    ("sleep", "bed", [1, 28, 29, 30, 31]),
    ("travel", "plane", [95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105]),
    ("home", "home", [2, 3, 4, 5, 10, 11]),
    ("food", "food", [69, 70, 71, 72, 76, 127]),
    ("people", "people", [47, 48, 77, 78, 79, 80, 81, 83, 84, 85, 86, 87, 89, 93, 108, 109, 112, 113, 114]),
    ("grief", "heart", [34, 35, 43, 46, 106, 122, 123]),
    ("debt", "wallet", [41, 90, 91]),
    ("illness", "health", [49, 50, 51, 124, 125]),
    ("fear", "shield", [36, 37, 38, 39, 40, 45, 82, 88, 92, 94, 126, 128]),
    ("funeral", "grave", [52, 53, 54, 55, 56, 57, 58, 59, 60]),
    ("nature", "cloud", [61, 62, 63, 64, 65, 66, 67, 110, 111]),
    ("jawami", "star", [107, 130, 131, 132]),
    ("istighfar", "repent", [44, 129]),
]

# أدعية قرآنية: (الخانة، سورة، من آية، إلى آية). تُعرض الآية كاملة بنصها.
QURAN = [
    ("prayer", 14, 40, 41),
    ("hajj", 2, 127, 128),
    ("travel", 23, 29, 29),
    ("travel", 17, 80, 80),
    ("people", 17, 24, 24),
    ("people", 25, 74, 74),
    ("people", 3, 38, 38),
    ("grief", 21, 87, 87),
    ("grief", 20, 25, 28),
    ("grief", 18, 10, 10),
    ("debt", 28, 24, 24),
    ("fear", 23, 97, 98),
    ("fear", 2, 250, 250),
    ("istighfar", 7, 23, 23),
    ("istighfar", 3, 147, 147),
    ("istighfar", 3, 193, 193),
    ("istighfar", 23, 118, 118),
    ("istighfar", 59, 10, 10),
    ("jawami", 2, 201, 201),
    ("jawami", 2, 286, 286),
    ("jawami", 3, 8, 8),
    ("jawami", 20, 114, 114),
    ("illness", 21, 83, 83),
    ("funeral", 71, 28, 28),
]


def ws(s):
    """تنظيف شكلي فقط: السطور الحرفية \\n تصير أسطرًا حقيقية، والفراغات المتكررة تُختصر."""
    s = (s or "").replace("\\r", "").replace("\\n", "\n")
    s = re.sub(r"[ \t\u00a0]+", " ", s)
    s = re.sub(r" ?\n ?", "\n", s)
    s = re.sub(r"\n{3,}", "\n\n", s)
    return s.strip()


_AR_DIGITS = str.maketrans("٠١٢٣٤٥٦٧٨٩", "0123456789")


def latin_digits(s):
    """علامات الحواشي (١) داخل النصوص اللاتينية تُكتب بأرقام لاتينية."""
    return s.translate(_AR_DIGITS)


def norm_ar(s):
    s = re.sub(r"[ؐ-ًؚ-ٰٟۖ-ۭـ]", "", s or "")
    s = re.sub("[إأآٱ]", "ا", s).replace("ى", "ي").replace("ة", "ه")
    s = s.replace("ؤ", "و").replace("ئ", "ي")
    s = re.sub(r"[^ء-ي ]", " ", s)
    return re.sub(r"\s+", " ", s).strip()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--sql", required=True)
    ap.add_argument("--api", required=True)
    ap.add_argument("--titles", required=True)
    ap.add_argument("--repo", default=".")
    ap.add_argument("--out", default="assets/duas/duas.json")
    a = ap.parse_args()

    db = sqlite3.connect(":memory:")
    db.executescript(open(a.sql, encoding="utf-8").read())

    api = {}
    for ch in json.load(open(a.api, encoding="utf-8-sig"))["English"]:
        for t in ch["TEXT"]:
            api[t["ID"]] = t
    titles_src = json.load(open(a.titles, encoding="utf-8-sig"))
    title_keys = list(titles_src.keys())  # الفهرس 2.. = المجموعة 1..

    groups = {}
    for gid, en, ms, idn in db.execute("select id,en_title,ms_title,in_title from dua_group order by id"):
        groups[gid] = {
            "t": {"ar": ws(title_keys[gid + 1]), "en": latin_digits(ws(en)), "ms": latin_digits(ws(ms)), "id": latin_digits(ws(idn))},
            "items": [],
        }

    exact = 0
    for did, gid, ar, en, enr, ms, msr, idn, idr in db.execute(
        "select id,group_id,ar_dua,en_translation,en_reference,ms_translation,ms_reference,"
        "in_translation,in_reference from dua order by id"
    ):
        item_ar = ws(ar)
        t = api.get(did)
        rep = 1
        if t:
            rep = max(1, int(t.get("REPEAT") or 1))
            api_ar = ws(t.get("ARABIC_TEXT") or "")
            if api_ar and norm_ar(api_ar) == norm_ar(item_ar):
                item_ar = api_ar
                exact += 1
        groups[gid]["items"].append(
            {
                "i": did,
                "r": rep,
                "ar": item_ar,
                "en": latin_digits(ws(en)),
                "ms": latin_digits(ws(ms)),
                "id": latin_digits(ws(idn)),
                "ref": {"en": latin_digits(ws(enr)), "ms": latin_digits(ws(msr)), "id": latin_digits(ws(idr))},
            }
        )

    # تحقق: كل مجموعة (عدا 27) في خانة واحدة بالضبط.
    seen = {}
    for cid, _, gids in CATEGORIES:
        for g in gids:
            assert g not in seen, (g, cid, seen[g])
            seen[g] = cid
    missing = [g for g in groups if g not in seen and g != 27]
    assert not missing, missing
    assert all(g in groups for g in seen)

    # الأدعية القرآنية.
    q = json.load(gzip.open(f"{a.repo}/assets/quran/quran_data.json.gz"))
    order = {(x["s"], x["a"]): n for n, x in enumerate(q["ayahs"])}
    text = {(x["s"], x["a"]): x["t"] for x in q["ayahs"]}
    trs = {}
    for lang, key in (("en", "english_saheeh"), ("ms", "malay_basumayyah"), ("id", "indonesian_affairs")):
        trs[lang] = json.load(gzip.open(f"{a.repo}/assets/quran/translations/{key}.json.gz"))["t"]

    def tr_clean(s):
        # علامات الحواشي الرقمية [12] فقط (وليست الإضافات التفسيرية مثل [All]).
        return ws(re.sub(r"\[\d+\]", "", s))

    quran = []
    for cat, s, f, to in QURAN:
        vs = range(f, to + 1)
        item = {
            "i": f"q{s}-{f}" + (f"-{to}" if to != f else ""),
            "s": s,
            "a": f,
            "to": to,
            "cat": cat,
            "ar": ws(" ".join(text[(s, v)] for v in vs)),
        }
        for lang in ("en", "ms", "id"):
            item[lang] = tr_clean(" ".join(trs[lang][order[(s, v)]] for v in vs))
        quran.append(item)

    out = {
        "version": 1,
        "categories": [{"id": c, "icon": ic, "groups": g} for c, ic, g in CATEGORIES],
        "groups": {str(k): v for k, v in sorted(groups.items())},
        "quran": quran,
    }
    import os

    os.makedirs(os.path.dirname(a.out), exist_ok=True)
    with open(a.out, "w", encoding="utf-8") as fh:
        json.dump(out, fh, ensure_ascii=False, separators=(",", ":"))
    n = sum(len(g["items"]) for g in groups.values())
    print(f"groups={len(groups)} duas={n} api_arabic_used={exact} quran={len(quran)} bytes={os.path.getsize(a.out)}")


if __name__ == "__main__":
    main()
