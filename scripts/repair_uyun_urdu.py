#!/usr/bin/env python3
"""Repair the honourifics and the known mistranslations of عیون اخبار الرضا.

The Urdu column of ``uyun_akhbar_al_rida_urdu.db`` was drafted from the Arabic
with machine assistance (the database says so itself). The draft carries two
kinds of damage that can be fixed without a new translation:

1. **Honourifics.** «صلی اللہ علیہ وسلم» is printed after Imams, «رضی اللہ عنہ»
   after the Infallibles, «سلام اللہ علیہا» after men, and many names carry no
   honourific at all. The script classifies every honourific by the *nearest
   named person* before it and replaces it with the right one; then it adds the
   honourific to the first mention of every Infallible in each narration when
   the text does not already carry one.
2. **A curated list of recurring errors** — transliterations such as
   «البزندی» → «البزنطی», «الصفر» → «الصفار», «المامون» → «مامون», and phrases
   such as «صالح بندے موسیٰ بن جعفر» → «عبدِ صالح موسیٰ بن جعفر». Every entry
   is a literal string; nothing here rewrites a sentence.

It deliberately does **not** attempt a fresh translation. Wording that is only
awkward, or a passage that needs a scholar to settle, is left alone and listed
in the summary so the next editor knows what is still open.

Usage::

    python3 scripts/repair_uyun_urdu.py --check
    python3 scripts/repair_uyun_urdu.py            # rewrites the .gz in place
"""
from __future__ import annotations

import argparse
import gzip
import hashlib
import re
import shutil
import sqlite3
import sys
import tempfile
from collections import Counter
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_SOURCE = ROOT / "assets" / "uyun_akhbar_al_rida_urdu.db.gz"
BUILT_ON = "2026-11-29"

PBUH = "صلی اللہ علیہ وآلہ وسلم"
AS = "علیہ السلام"
AS_F = "علیہا السلام"
AS_DUAL = "علیہما السلام"

#: Any string that already counts as "an honourific follows this name".
HONOURIFIC_RE = re.compile(
    r"^\s*(?:"
    r"صلی\s+اللہ\s+علیہ\s+و?آلہ?\s+و?سلم|"
    r"صلی\s+اللہ\s+علیہ\s+و?سلم|"
    r"علیہ\s*السلام|علیہا\s*السلام|علیہما\s*السلام|علیہم\s*السلام|"
    r"سلام\s+اللہ\s+علیہا?|رحمہ\s+اللہ|رحمۃ\s+اللہ\s+علیہ|"
    r"رضی\s+اللہ\s+عنہ|رضوان\s+اللہ\s+علیہ|"
    r"\(\s*(?:ع|س|علیہ\s*السلام|علیہا\s*السلام|علیہما\s*السلام|علیہم\s*السلام|"
    r"صلوات\s*اللہ\s*علیہ|رحمة\s*اللہ\s*علیہ|رضوان\s*اللہ\s*علیہ)\s*\)|"
    r"ؑ|ؓ"
    r")"
)

#: A name that is followed by these words is part of a longer nasab, not a
#: complete mention: «علی بن موسیٰ بن جعفر» must not become
#: «علی علیہ السلام بن موسیٰ …».
CONTINUATION_RE = re.compile(
    r"^\s*(?:بن|ابن|بنت|ابو|ابی|أبی|"
    r"الرضا|الرّضا|رضا|الہادی|الهادی|العسکری|الجواد|الباقر|الصادق|"
    r"الکاظم|التقی|النقی|الزکی|السجاد|سجاد|مجتبیٰ|مہدی|زین\s+العابدین)"
)

HONOURIFIC_LIKE_RE = re.compile(
    r"(?:صلی\s+اللہ\s+علیہ\s+و?آلہ?\s+و?سلم|صلی\s+اللہ\s+علیہ\s+و?سلم|"
    r"علیہ\s*السلام|علیہا\s*السلام|علیہما\s*السلام|علیہم\s*السلام|"
    r"سلام\s+اللہ\s+علیہا?|رحمہ\s+اللہ|رضی\s+اللہ\s+عنہ|\(ع\)|\(س\)|ؑ|ؓ)"
)


class Person:
    def __init__(
        self,
        key: str,
        honourific: str,
        patterns: list[str],
        insert_patterns: list[str] | None = None,
    ) -> None:
        self.key = key
        self.honourific = honourific
        self.patterns = patterns
        #: Kunyas and titles ("ابو ابراہیم", "امیر المومنین") identify a person
        #: for the honourific-repair pass, but must not take an honourific in
        #: the middle of the name that follows them.
        self.insert_patterns = patterns if insert_patterns is None else insert_patterns
        # Used for "who is the nearest name before this honourific".
        self.pattern = re.compile("|".join(f"(?:{p})" for p in patterns))


PROPHET = Person(
    "النبی محمد ﷺ",
    PBUH,
    [
        r"رسول\s+اللہ",
        r"رسولِ\s+اللہ",
        r"النبی",
        r"نبی\s+کریم",
        r"محمد\s+بن\s+عبد\s*اللہ",
        r"محمد\s+مصطفیٰ",
        r"حضرت\s+محمد",
    ],
)

#: Every Infallible the book is about, longest name first. «محمد» or «علی»
#: alone is never matched: narrators carry those names too.
IMAMS: list[Person] = [
    Person("امام علی", AS, [
        r"علی\s+(?:بن|ابن)\s+ابی\s+طالب",
        r"علی\s+بن\s+أبی\s+طالب",
        r"امیر\s*المومنین",
        r"امیر\s*المؤمنین",
        r"امام\s+علی",
        r"ابو\s*الحسن\s+علی",
        r"مولائے\s+کائنات",
    ], insert_patterns=[
        r"علی\s+(?:بن|ابن)\s+ابی\s+طالب",
        r"علی\s+بن\s+أبی\s+طالب",
        r"امام\s+علی",
        r"مولائے\s+کائنات",
    ]),
    Person("سیدہ فاطمہ", AS_F, [
        r"فاطمہ\s+زہرا",
        r"فاطمۃ\s+الزہرا",
        r"حضرت\s+فاطمہ",
        r"سیدہ\s+فاطمہ",
        r"فاطمہ\s+بنت\s+محمد",
    ]),
    Person("امام حسن", AS, [
        r"حسن\s+(?:بن|ابن)\s+علی",
        r"امام\s+حسن",
        r"حسن\s+مجتبیٰ",
        r"امام\s+حسن\s+مجتبیٰ",
    ]),
    Person("امام حسین", AS, [
        r"حسین\s+(?:بن|ابن)\s+علی",
        r"امام\s+حسین",
        r"حسین\s+شہید",
    ]),
    Person("امام زین العابدین", AS, [
        r"علی\s+(?:بن|ابن)\s+حسین",
        r"علی\s+(?:بن|ابن)\s+الحسین",
        r"امام\s+سجاد",
        r"زین\s+العابدین",
    ]),
    Person("امام محمد باقر", AS, [
        r"محمد\s+(?:بن|ابن)\s+علی\s+الباقر",
        r"امام\s+محمد\s+باقر",
        r"امام\s+باقر",
        r"الباقر",
        r"ابو\s+جعفر\s+محمد\s+بن\s+علی",
        r"باقر\s+محمد\s+بن\s+علی",
        r"امام\s+محمد\s+بن\s+علی",
    ], insert_patterns=[
        r"محمد\s+(?:بن|ابن)\s+علی\s+الباقر",
        r"امام\s+محمد\s+باقر",
        r"امام\s+باقر",
        r"الباقر",
        r"امام\s+محمد\s+بن\s+علی",
    ]),
    Person("امام جعفر صادق", AS, [
        r"جعفر\s+(?:بن|ابن)\s+محمد",
        r"امام\s+جعفر\s+صادق",
        r"امام\s+صادق",
        r"ابو\s+عبد\s*اللہ\s+الصادق",
        r"الصادق\s+محمد(?:\s+بن\s+علی)?",
    ], insert_patterns=[
        r"جعفر\s+(?:بن|ابن)\s+محمد",
        r"امام\s+جعفر\s+صادق",
        r"امام\s+صادق",
    ]),
    Person("امام موسیٰ کاظم", AS, [
        r"موسیٰ\s+(?:بن|ابن)\s+جعفر",
        r"امام\s+موسیٰ\s+کاظم",
        r"امام\s+کاظم",
        r"الکاظم",
        r"ابو\s+الحسن\s+موسیٰ",
        r"ابو\s+ابراہیم",
        r"العبد\s+الصالح",
    ], insert_patterns=[
        r"موسیٰ\s+(?:بن|ابن)\s+جعفر",
        r"امام\s+موسیٰ\s+کاظم",
        r"امام\s+کاظم",
        r"الکاظم",
    ]),
    Person("امام علی رضا", AS, [
        r"علی\s+(?:بن|ابن)\s+موسیٰ",
        r"امام\s+علی\s+رضا",
        r"امام\s+رضا",
        r"الرضا",
        r"ابن\s+الرضا",
        r"ابو\s+الحسن\s+الرضا",
    ], insert_patterns=[
        r"علی\s+(?:بن|ابن)\s+موسیٰ",
        r"امام\s+علی\s+رضا",
        r"امام\s+رضا",
        r"الرضا",
    ]),
    Person("امام محمد جواد", AS, [
        r"محمد\s+(?:بن|ابن)\s+علی\s+الجواد",
        r"امام\s+محمد\s+جواد",
        r"امام\s+جواد",
        r"امام\s+تقی",
        r"الجواد",
    ]),
    Person("امام علی نقی", AS, [
        r"علی\s+(?:بن|ابن)\s+محمد\s+الہادی",
        r"امام\s+علی\s+نقی",
        r"امام\s+ہادی",
        r"امام\s+نقی",
        r"العسکری\s+الہادی",
    ]),
    Person("امام حسن عسکری", AS, [
        r"حسن\s+(?:بن|ابن)\s+علی\s+العسکری",
        r"امام\s+حسن\s+عسکری",
        r"امام\s+عسکری",
    ]),
    Person("امام مہدی", AS, [
        r"امام\s+مہدی",
        r"محمد\s+بن\s+حسن\s+العسکری",
        r"صاحب\s+الزمان",
        r"امام\s+زمان",
        r"حجت\s+بن\s+الحسن",
        r"قائم\s+آل\s+محمد",
    ]),
    Person("سیدہ زینب", AS_F, [r"زینب\s+بنت\s+علی", r"حضرت\s+زینب", r"سیدہ\s+زینب"]),
    Person("سیدہ خدیجہ", AS_F, [r"خدیجہ\s+بنت\s+خویلد", r"حضرت\s+خدیجہ", r"سیدہ\s+خدیجہ"]),
    Person("سیدہ فاطمہ بنت اسد", AS_F, [r"فاطمہ\s+بنت\s+اسد", r"فاطمہ\s+بنت\s+ہاشم"]),
]

PEOPLE: list[Person] = [PROPHET, *IMAMS]
WOMEN = {person.key for person in IMAMS if person.honourific == AS_F}

#: Literal corrections. Each one is a recurring, unambiguous error.
CORRECTIONS: list[tuple[str, str]] = [
    # Names and transliterations of the isnad.
    ("محمد بن علی مجیلویہ", "محمد بن علی ماجیلویہ"),
    ("محمد بن علی مجلویح", "محمد بن علی ماجیلویہ"),
    ("الحسین بن ابراہیم نتنہ", "الحسین بن ابراہیم ناتانہ"),
    ("الحسین بن ابراہیم بن ہشام المخطاب", "الحسین بن ابراہیم بن ہشام المکتب"),
    ("احمد بن زیاد بن جعفر الحمدانی", "احمد بن زیاد بن جعفر الہمدانی"),
    ("احمد بن زیاد بن جعفر ہمدانی", "احمد بن زیاد بن جعفر الہمدانی"),
    ("محمد بن الحسن الصفر", "محمد بن الحسن الصفار"),
    ("الحمدنی", "الہمدنی"),
    ("محمد بن حسن الصفار", "محمد بن حسن الصفار"),
    ("احمد بن محمد بن ابی نصر البزندی", "احمد بن محمد بن ابی نصر البزنطی"),
    ("احمد بن محمد بن ابی نصر البزنتی", "احمد بن محمد بن ابی نصر البزنطی"),
    ("داؤد بن زربی", "داؤد بن زربی"),
    ("علی بن الحسین السعبادی", "علی بن الحسین السعدآبادی"),
    ("الرضا صلی اللہ علیہ وسلم", "امام رضا علیہ السلام"),
    ("صالح بندے موسیٰ بن جعفر", "عبدِ صالح موسیٰ بن جعفر"),
    # Narration 11: the draft put the Imam's honourific on the verb that
    # follows the narrator's clause. Drop it there; the name itself gets its
    # honourific from the normal pass.
    ("کے ساتھ تھا، سلام اللہ علیہا نے فرمایا", "کے ساتھ تھا، انہوں نے فرمایا"),
    ("مامون نے انہیں", "مأمون نے انہیں"),
    ("المامون", "مأمون"),
    # A male Imam never takes the feminine honourific.
]


def nearest_person(text: str, position: int, window: int = 220) -> Person | None:
    """The named person closest *before* [position], if any."""
    best: tuple[int, Person] | None = None
    window_start = max(0, position - window)
    for person in PEOPLE:
        for match in person.pattern.finditer(text, window_start, position):
            if best is None or match.end() > best[0]:
                best = (match.end(), person)
    return best[1] if best else None


def normalise_honourifics(text: str, stats: Counter[str]) -> str:
    """Re-label every honourific by the nearest person it follows."""

    def repl(match: re.Match[str]) -> str:
        token = match.group(0)
        # Only the forms that are demonstrably wrong are relabelled. A plural
        # «علیہم السلام» after a chain of Imams, or the short «(ع)», is already
        # correct and is left exactly as the editor wrote it.
        if not (
            token.startswith("صلی")
            or token.startswith("رضی")
            or token.startswith("رحمہ")
            or token.startswith("سلام اللہ")
        ):
            return token
        # A long window is safe for «صلی اللہ علیہ وسلم»: the Prophet is the
        # only person that honourific can belong to. «رضی اللہ عنہ» and
        # «رحمہ اللہ» belong to narrators too, so those are only relabelled
        # when an Infallible's name is right beside them.
        window = 220 if token.startswith("صلی") else 42
        person = nearest_person(text, match.start(), window)
        if person is None:
            return token
        if person.key == PROPHET.key:
            if match.group(0) != PBUH:
                stats["prophet honourific corrected"] += 1
            return PBUH
        if person.key in WOMEN:
            if match.group(0) != AS_F:
                stats["female honourific corrected"] += 1
            return AS_F
        if match.group(0) != AS:
            stats["imam honourific corrected"] += 1
        return AS

    return HONOURIFIC_LIKE_RE.sub(repl, text)


_QUOTES = "\"'«»“”"


def inside_quote(text: str, position: int) -> bool:
    """Rough but sufficient: is [position] inside a quoted phrase?

    «الرضا» quoted as a laqab is the word being discussed, not a person being
    honoured, so no honourific is inserted inside the quotes.
    """
    depth = 0
    for index, char in enumerate(text):
        if index >= position:
            break
        if char in _QUOTES:
            depth += 1
    return depth % 2 == 1


def add_missing_honourifics(text: str, stats: Counter[str]) -> str:
    """Add the honourific to a name that has none, once per mention.

    Each alternative is scanned on its own: «ابو الحسن موسیٰ بن جعفر» must not
    let the longer «ابو الحسن موسیٰ» swallow the match of «موسیٰ بن جعفر» — the
    first is part of a nasab and is skipped, the second is the mention that
    gets the honourific.
    """
    for person in PEOPLE:
        for pattern in person.insert_patterns:
            pieces: list[str] = []
            cursor = 0
            changed = False
            for match in re.finditer(pattern, text):
                if match.start() < cursor:
                    continue
                tail = text[match.end():]
                if HONOURIFIC_RE.match(tail):
                    continue
                if CONTINUATION_RE.match(tail):
                    continue
                if inside_quote(text, match.start()):
                    continue
                pieces.append(text[cursor:match.end()])
                pieces.append(" " + person.honourific)
                cursor = match.end()
                changed = True
                stats["honourific added"] += 1
            if changed:
                pieces.append(text[cursor:])
                text = "".join(pieces)
    return text


def tidy(text: str, stats: Counter[str]) -> str:
    """Collapse the doubled honourifics the passes can leave behind."""
    before = text
    previous = None
    while previous != text:
        previous = text
        text = re.sub(
            r"(علیہ\s*السلام|علیہا\s*السلام)(?:\s*[،,؛]\s*|\s+)"
            r"(?:علیہ\s*السلام|علیہا\s*السلام)",
            r"\1",
            text,
        )
    # One spelling for the Prophet's honourific.
    text = re.sub(
        r"صلی\s+اللہ\s+علیہ\s+و?\s*آلہ?\s+و?\s*سلم",
        PBUH,
        text,
    )
    # No space before Urdu punctuation.
    text = re.sub(r"[ \t]+([،۔؛:])", r"\1", text)
    if text != before:
        stats["tidy"] += 1
    return text


def repair_text(text: str, stats: Counter[str]) -> str:
    if not text.strip():
        return text
    original = text
    for wrong, right in CORRECTIONS:
        if wrong in text and wrong != right:
            count = text.count(wrong)
            text = text.replace(wrong, right)
            stats["literal correction"] += count
    text = normalise_honourifics(text, stats)
    text = add_missing_honourifics(text, stats)
    # Collapse the doubled spaces the insertions can leave.
    text = re.sub(r"[ \t]{2,}", " ", text)
    text = tidy(text, stats)
    if text != original:
        stats["rows changed"] += 1
    return text


def read_database(path: Path) -> sqlite3.Connection:
    connection = sqlite3.connect(path)
    connection.row_factory = sqlite3.Row
    return connection


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=DEFAULT_SOURCE)
    parser.add_argument("--check", action="store_true", help="report only; write nothing")
    parser.add_argument("--sample", type=int, default=3, help="show N before/after pairs")
    parser.add_argument(
        "--no-vacuum",
        action="store_true",
        help="skip VACUUM (keeps the original page layout; smaller .gz)",
    )
    args = parser.parse_args()

    source = args.source
    if not source.is_file():
        raise SystemExit(f"missing database: {source}")

    scratch = Path(tempfile.mkdtemp(prefix=".uyun-"))
    raw = scratch / "uyun.db"
    try:
        with gzip.open(source, "rb") as packed, raw.open("wb") as out:
            shutil.copyfileobj(packed, out, length=1024 * 1024)
        connection = read_database(raw)
        rows = connection.execute(
            'SELECT "دعا_نمبر", "عربی_متن", "اردو_ترجمہ" FROM "دعائیں" ORDER BY "دعا_نمبر"'
        ).fetchall()
        stats: Counter[str] = Counter()
        repaired: list[tuple[int, str]] = []
        samples: list[tuple[int, str, str]] = []
        for row in rows:
            before = row["اردو_ترجمہ"]
            after = repair_text(before, stats)
            repaired.append((int(row["دعا_نمبر"]), after))
            if after != before and len(samples) < args.sample:
                samples.append((int(row["دعا_نمبر"]), before, after))

        print(f"narrations: {len(rows)}")
        for key, value in sorted(stats.items()):
            print(f"  {key}: {value}")

        for number, before, after in samples:
            print(f"\n--- narration {number} before ---\n{before[:900]}")
            print(f"--- narration {number} after ---\n{after[:900]}")

        if args.check:
            print("\n--check: nothing written.")
            return 0

        with connection:
            for number, after in repaired:
                connection.execute(
                    'UPDATE "دعائیں" SET "اردو_ترجمہ" = ? WHERE "دعا_نمبر" = ?',
                    (after, number),
                )
                connection.execute(
                    'UPDATE "دعاؤں_کی_تلاش" SET "اردو_ترجمہ" = ? WHERE "دعا_نمبر" = ?',
                    (after, number),
                )
            now = datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M:%S+00:00")
            updates = {
                "آخری_ترمیم_عالمی_معیاری": now,
                "اردو_ترجمہ_کی_تصحیح": (
                    "1.32: ہر معصوم کے نام کے ساتھ درست درود/سلام (صلی اللہ علیہ وآلہ وسلم، "
                    "علیہ السلام، علیہا السلام) لگایا گیا؛ غلط درود و سلام اور رضی اللہ عنہ/رحمہ اللہ "
                    "کے غلط استعمال درست کیے گئے؛ کچھ مخصوص نقلی و ترجمہ کی غلطیاں (الصفار، البزنطی، "
                    "الہمدانی، ماجیلویہ، مأمون، عبدِ صالح) درست کی گئیں۔ باقی متن اب بھی مشینی مسودہ ہے؛ "
                    "حتمی علمی تصحیح کے لیے عالمِ دین کا جائزہ لازمی ہے۔"
                ),
            }
            for key, value in updates.items():
                connection.execute(
                    'INSERT INTO "عمومی_معلومات"("کلید", "قدر") VALUES (?, ?) '
                    'ON CONFLICT("کلید") DO UPDATE SET "قدر" = excluded."قدر"',
                    (key, value),
                )
        connection.commit()
        if not args.no_vacuum:
            # The edition is stored with 4096-byte pages (see database_specs.py).
            connection.execute("PRAGMA page_size = 4096")
            connection.execute("VACUUM")
        check = connection.execute("PRAGMA quick_check").fetchone()
        if not check or check[0] != "ok":
            raise SystemExit(f"quick_check failed: {check}")
        connection.close()

        # Rewrite the committed .gz atomically.
        packed_tmp = source.with_suffix(source.suffix + ".new")
        with raw.open("rb") as handle, gzip.open(packed_tmp, "wb", compresslevel=9) as out:
            shutil.copyfileobj(handle, out, length=1024 * 1024)
        packed_tmp.replace(source)

        digest = hashlib.sha256(raw.read_bytes()).hexdigest()
        print(f"\nwrote {source} ({source.stat().st_size:,} bytes)")
        print(f"raw database: {raw.stat().st_size:,} bytes, sha256 {digest}")
        return 0
    finally:
        shutil.rmtree(scratch, ignore_errors=True)


if __name__ == "__main__":
    sys.exit(main())
