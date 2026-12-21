# ShiaVerse 1.35.0 (versionCode 10059)

Six requests from the owner, plus the work needed to ship them over an existing
install without touching a reader's data.

The install is an update, not a new app: `applicationId` `com.shiaai.app` and
the owner's signing key are unchanged, `versionCode` moves 10058 → 10059, and
nothing in the library, bookmarks, tasbeeh counts or saved reading positions
changes format. Data downloaded in 1.34 stays where it is.

## 1. The Quran translation ends its sentences with ۔

The shipped translation broke 3 963 of its 6 236 verses with `" — "` — 22 804
dashes in all — where an Urdu sentence should simply have stopped. On a phone
that reads as a clipped line, not as punctuation.

* `urduFullStops()` in `app/lib/text_utils.dart` turns every dash *between
  words* into `۔`, collapses `۔ ۔`, drops a stop stranded at the start of a
  line and tidies the spaces the swap leaves behind.
* A dash touching a digit is left alone: `۱۶۵–۱۶۶` and `72-73` are ayah and page
  ranges, not sentence ends. The `talighe` commentary keeps its own dashes for
  the same reason — there they mark a parenthetical, not the end of a sentence.
* It is applied where the row is read (`_quranPassage`) and where the search
  index is written (`_indexedUrdu`), so the reader, the search results, the
  moment card, the launcher plate, the share poster and the daily study all show
  the same punctuation.
* The database itself is untouched: it is hash-pinned in
  `assets/database-manifest.json`, and rewriting it would break every installed
  copy for a punctuation fix.

Verified against the real corpus before shipping: 3 963 verses changed, no
`—` left in the translation column, no verse emptied, no range damaged.

## 2. The share poster really leaves the phone

The first build drew the poster, opened the chooser, and then — on WhatsApp —
delivered nothing; on Telegram the reader got the caption without the picture.
Both symptoms come from the same place: the image handover failed quietly and
the code fell back to a text-only share.

`ShareCenter` no longer decodes and re-encodes the poster (`BitmapFactory` +
`PNG 100` cost a full encode of a 1080 x 1350 frame, and a failed decode silently
turned the share into text). It now:

* writes the PNG bytes to `cache/share/shiaverse-<ms>.png` **exactly as Flutter
  drew them**, after checking the PNG signature;
* hands the chooser a `FileProvider` URI of `${applicationId}.share` and puts
  the same URI in `ClipData`, so the chooser can read it before any app is
  picked;
* **grants the read permission to every app that can answer the share, by
  name** — `queryIntentActivities` + `grantUriPermission`. This is the piece
  WhatsApp on several vendor ROMs needs; it reads `EXTRA_STREAM` through its own
  process and never inherits the chooser's grant;
* answers with a status string (`ok`, `no-target`, `not-an-image`, …) instead of
  a bare boolean. The dialog stays open, writes the reason under the picture and
  offers **گیلری میں** — `MediaStore` into `Pictures/ShiaVerse`, the path no
  messenger can refuse. (Android 10 and later; older releases report
  `unsupported` and the reader shares instead.)

The caption that travels with the picture is unchanged: matn, tarjuma,
reference, and the ShiaVerse line.

## 3. دینی مسائل: in the app, not in the APK

The two marja books (`najafi_urdu_fatawa.sqlite`, `sistani_urdu_fatawa.sqlite`,
19.5 MB unpacked) are delivered the way they always were on the wire — downloaded
per book from the `databases-v2` release, verified against a pinned SHA-256, and
read locally afterwards — and this release makes that visible and guarded:

* the collection screen now says so on every card that is not installed
  («APK میں شامل نہیں — ڈاؤن لوڈ کریں») instead of a bare «ابھی نصب نہیں»;
* a **rights panel** on the same screen states the ground the library stands on:
  the Urdu is this project's own rendering of each marja's published rulings,
  every answer keeps the link to the official page so the wording can be checked
  at its source, the app is free, carries no advertising, has no paid tier, and
  nothing in it is sold — and a rights-holder who objects can write to the
  address in سیٹنگز › کریڈٹس and the text will be removed;
* `scripts/verify_apk_data.py` fails the build if a fatwa book finds its way back
  into `app/assets/databases/`, or into any built APK, or if the manifest ever
  loses an entry or its digest. It runs twice in the workflow: over the source
  tree, and over every APK that was built.

The rest of the corpus is unchanged. The Quran, Mafatih al-Jinan, the six
Sahifas and the encyclopedia stay bundled where bundling has a reason (a first
run with no network), and the eleven hadith books remain downloads.

## 4. The launcher plate is a window on the app

**حدیثِ وقت** now carries the day it belongs to, and tapping it lands on the
narration it is showing:

* **clock** — an `android.widget.TextClock`, so it ticks without waking the app
  or waiting for the fifteen-minute alarm;
* **Islamic date** — the app publishes four hundred days of its *own* lunar
  calendar (`widget_hijri_days` + `widget_hijri_start`) and the plate looks
  today up in it. The app's calendar reads the moon for the reader's own town
  (`LunarHijri`), which no copy could reproduce exactly, so the plate uses the
  app's answers instead of an approximation. Past the end of the list it falls
  back to a Kotlin copy of the Umm al-Qura table in `HijriCalendar.kt`;
  `scripts/check_hijri_parity.py` fails the build if that copy ever drifts from
  `app/lib/astro/hijri_calendar.dart`;
* **town and weather** — `widget_location`, `widget_temperature`,
  `widget_weather`, published by the prayer controller and by the weather badge
  from the reading the app actually fetched. A reading older than ninety minutes
  is hidden rather than shown as current;
* **the Gregorian day** and the next prayer stay on the plate as before;
* **tap to open the exact line** — the narration carries its address
  (`shiaai://reader?book=hakam&record_id=…&section_id=…`, the same `Parags` key
  the Dart side resolves), so `MainActivity` opens the reader on the very line
  the plate is showing, in the right book and the right chapter. A built-in
  fallback narration has no address and simply opens the app.

Both layouts were rebuilt (`layout/` and `layout-v26/`, the latter setting the
Urdu in the Hashmi Nastaleeq resource). The clock, the weather figure and the
date keep the system face: they are numbers first.

## 5. No screenshot lock

`FLAG_SECURE` is gone (`MainActivity`). Readers do photograph a page to send to
someone, and on some phones the flag also blanked the recitation page in split
screen. What remains cannot be taken away from a reader: the release is built
with `--obfuscate --split-debug-info`, WebView debugging is off, `allowBackup`
is false, and the library is copied through its own share button, deliberately.

## 6. Checks added

| check | what it protects |
| --- | --- |
| `scripts/check_hijri_parity.py` | the plate's Islamic date is the app's |
| `scripts/verify_apk_data.py` | no fatwa book in the bundle or the APKs |
| `tests/test_widget_and_data_guards.py` | both of the above, in `unittest` |
| `urduFullStops` tests | ranges survive, dashes become ۔ |
| share-dialog test | the gallery button is always reachable |

## Verified before publishing

* `python scripts/check_dart.py` — 90 files, no syntax, import or symbol problems.
* `python -m unittest discover` — corpus, tooling and the new guards.
* `flutter analyze` and the 300-test suite in the workflow, then the emulator
  install/launch and the upgrade-over-previous-version check.

Sizes (arm64-v8a): the split APK is ~79 MB, the universal one ~116 MB — the same
as 1.34, because this release adds Kotlin and layouts, not data.
