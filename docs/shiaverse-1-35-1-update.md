# ShiaVerse 1.35.1 (versionCode 10060)

A one-day follow-up to 1.35.0, for the two things readers found first.

## 1. The share sheet: "The authority … does not match"

```
error: The authority com.shiaai.app.share does not match the one of the
contentProvider: com.shiaai.app.updates
```

That line — now printed by the poster dialog instead of the dialog closing on a
share that never happened — is the whole bug, and it predates 1.35: the app
declared `androidx.core.content.FileProvider` **twice**, once for the downloaded
update package (`.updates`) and once for the poster (`.share`). AndroidX's
provider is one class with one authority per process, so the second declaration
resolved to the first one's instance and every poster share threw before the
chooser opened. On Telegram this looked like "the caption arrived"; on WhatsApp,
"nothing was sent".

The fix is to stop asking AndroidX to be two things at once:

* one provider, authority `${applicationId}.files`;
* one paths file, `res/xml/file_paths.xml`, listing both directories it serves —
  `external-files-path Download/` (the update package, handed to the package
  installer) and `cache-path share/` (the poster);
* `AppUpdate.kt` and `ShareCenter.kt` both ask for that one authority, and
  `update_file_paths.xml` / `share_file_paths.xml` are deleted.

Everything 1.35 added around the share stays: the PNG is written byte for byte,
the chooser gets `ClipData`, every app that can take the picture is granted the
read permission by name, and a failure keeps the dialog open with the reason and
the **گیلری میں** button (`Pictures/ShiaVerse`) under it.

## 2. The plate's clock

The widget's time read like a caption — small, next to the title, without
seconds. It now:

* runs with seconds (`h:mm:ss`, and `HH:mm:ss` where the phone uses a 24-hour
  clock), so it is visibly alive;
* sits in a gold-rimmed chip one size above the title (22 sp on the full plate,
  17 sp on the compact one);
* **scales with the plate.** `widgetScale()` takes the launcher's reported cell
  size, compares it with the three-by-two baseline, and multiplies every size on
  the plate — narration, reference, date, town, weather, next prayer and clock.
  A widget dragged out to four cells gets larger type; one squeezed to two gets
  smaller type that still fits, clamped between 0.82x and 1.75x.

## 3. The Play Store bundle

The release workflow now builds `flutter build appbundle` with the same sources,
the same signing key and the same obfuscation as the APKs, and publishes it as
`ShiaVerse-<version>.aab` on the release, with its size and SHA-256 recorded in
the release notes and in a build notice.

It is a release asset rather than a committed file on purpose: an AAB carrying
three ABIs is larger than the universal APK (~115 MB), and GitHub refuses any
single file above 100 MiB. Play Console wants the file, not the repository:
download it from the release and upload it there.

## Verified

* the workflow: analyze, the 300-test suite, both APK builds, the new AAB build,
  the per-ABI and bundle publishing, the emulator install/launch and the
  "hosted APK is the APK we built" check;
* `scripts/verify_apk_font.py` and `scripts/verify_apk_data.py` on every APK;
* `scripts/check_hijri_parity.py` for the plate's calendar.
