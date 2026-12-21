# ShiaVerse 1.34.0 (versionCode 10058)

Everything in this release is one of eight requests from the owner, plus the
work needed to ship them without breaking an existing install.

## 1. The Arabic face is Hashmi Qalmi Arabic

* `app/assets/fonts/HashmiQalmiArabic-Regular.ttf` — the owner's own file
  (2 100 736 bytes, from the Drive folder **Hashmi fonts**) — is the only
  Arabic face in the app. `kArabicFont` in `app_theme.dart` is
  `HashmiQalmiArabic`, and `pubspec.yaml` declares that one family.
* The retired **AlQalam Quran Majeed Web** font is deleted from
  `app/assets/fonts/`, from the `fonts:` block, and from every APK. The
  unreferenced **Amiri** family was dropped from `pubspec.yaml` at the same
  time (the preview scripts and the layout test still read the file from disk);
  it is not shipped.
* `scripts/verify_apk_font.py` now checks both faces on every built APK: the
  Urdu Nastaleeq resource exactly once, the Arabic face exactly once, and no
  AlQalam file at all.
* The font is fetched from Drive by `.github/workflows/fetch-font.yml` (a
  runner can reach Drive; the build sandbox cannot) and committed to the
  repository, so the APK is reproducible without the Drive file.

## 2. Portrait lock, edge-to-edge home, tablet type size

* **Portrait:** `MainActivity` is declared `android:screenOrientation="portrait"`
  and `main()` still calls `setPreferredOrientations([portraitUp])`. Phone and
  tablet both.
* **Edge to edge:** `homeCanvasScale()` in `home_dashboard.dart` lifts the
  1.45x width cap above the 600 dp tablet breakpoint, so the fifteen containers
  are stretched until they touch both sides of a tablet window. The dock uses
  the same scale, so it stays flush with the dashboard.
* **Tablet text:** `DeviceProfile` (`app/lib/device_profile.dart`) measures the
  window once at startup. `ReaderPreferences.effectiveScale` multiplies the
  reader's saved size by 1.18 on a tablet only. On a phone
  `effectiveScale == fontScale`, byte for byte.
* The status bar and navigation bar stay transparent (`SystemUiMode.edgeToEdge`).

## 3. The code and the screens cannot be lifted out

* `FLAG_SECURE` on the main window: screenshots, screen recording and the
  recent-apps thumbnail are blanked; a screenshot app cannot capture the pages.
* `WebView.setWebContentsDebuggingEnabled(false)` — no USB inspection of the
  recitation page.
* Release builds are already `--obfuscate --split-debug-info=build/debug-symbols`
  (CI), so Dart names do not survive in the APK and the symbol file is not
  published. `android:allowBackup="false"` keeps app data out of ADB backups.
* The readers never build `SelectableText` (only the explicit
  `JustifiedText(selectable: true)` path would), so long-press copying is not
  offered in the reading flow.
* A determined owner of a rooted device can still inspect any APK. This closes
  the practical routes — screenshot, screen recording, USB WebView, readable
  symbol names — not the physics of a rooted phone.

## 4. حدیثِ وقت — a hadith, every 15 minutes

* `MomentWidgetProvider` reads `hakam.db` (غرر الحکم) then `hidaya.db`
  (وسیلۃ الحکم), then the cache the app writes. `quran.db` is no longer a
  source, so no ayah can appear on the plate.
* A self-re-arming `AlarmManager` tick (`setAndAllowWhileIdle`, 15 minutes)
  refreshes the plate and arms the next tick; it is re-armed on
  `BOOT_COMPLETED`, on `MY_PACKAGE_REPLACED`, and on every widget update. The
  manifest's `updatePeriodMillis` is 30 minutes — the platform's floor — as a
  fallback only.
* The widget title is **حدیثِ وقت**; the built-in fallback narrations are
  hadith, not ayat.
* In the app, the home card (`_MomentCard`) asks
  `momentPassages(hadithOnly: true)` and re-rolls itself every 15 minutes
  (`kMomentAutoAdvance`), showing a random narration each time. Its built-in
  fallback pool is filtered to narrations too.

## 5. Share as a poster

* The card grew a share icon (`home-moment-share`) beside its «next» button.
* `showMomentPoster()` opens a preview of the finished picture:
  `MomentPoster` is a 360 x 450 design painted with the app's own faces — gold
  double frame, the matn in Hashmi Qalmi Arabic, the Urdu tarjuma, the
  reference, the ShiaVerse mark and «ShiaVerse ایپ سے».
* On confirm the poster is captured at `pixelRatio 3` (1080 x 1350 PNG) and
  passed to `com.shiaai.app/share`, which writes it into the app cache, hands
  the chooser a read-only `FileProvider` URI (`${applicationId}.share`,
  `res/xml/share_file_paths.xml`, merged into `res/xml/file_paths.xml` in 1.35.1)
  and fires `ACTION_SEND` with the caption. The
  text-only share and the clipboard are the fallbacks.
* Nothing is uploaded anywhere: the picture is made on the phone.

## 6. The temperature appears when the network does

`WeatherBadge` already asked Open-Meteo on start and every 15 minutes. It now
also retries every 20 seconds while it has no reading, and immediately on
`AppLifecycleState.resumed`, so the badge fills in by itself the moment the
phone is online — no app restart, no 15-minute wait.

## 7. The update is smaller, and the version is honest

* **Why the version looked old.** The About value comes from the APK's
  `versionName`. Rebuilding the same `app-v1.33.7` tag with the same
  `version: 1.33.7` produced a different APK with an identical version string,
  so "updated" and "old" looked the same. Every published build now bumps
  `version` **and** versionCode, and Settings › اپ ڈیٹ shows
  `AppUpdates.versionInfo()` — read from `PackageManager` at runtime
  (`1.34.0 (10058)`), never a constant in the source.
* **Why it was slow.** The updater downloaded the 76 MB universal APK. It now
  asks the phone for `Build.SUPPORTED_ABIS`, and
  `selectAppUpdate(..., abis:)` picks `ShiaVerse-<version>-<abi>.apk` when the
  release publishes it (79.3 MB for arm64 against 115.6 MB universal in
  1.34.0); the universal APK remains the fallback. `AppUpdate.start()` accepts the per-ABI URLs and still verifies the
  SHA-256, the signature and a higher versionCode before installing.
* Settings gained an **اپ ڈیٹ چیک کریں** button for a retry after a failed
  download.

## 8. An APK that updates in place

* Same application id (`com.shiaai.app`), same signing key (the repository CI
  key unless the owner's production secrets are set), and a versionCode that
  only goes up: `1.34.0+10058` installs straight over `1.33.7+10057` and keeps
  downloaded books, bookmarks and reading positions.
* CI still publishes the universal APK plus the three per-CPU splits, all with
  one versionCode, and still clean-installs and launches the release on an
  Android 15 emulator before the download link appears.

## Verification

* `python scripts/check_dart.py` — 90 files, no unresolved imports or removed
  symbols.
* `flutter analyze` and `flutter test` on the CI runner, including the new
  `device_profile_test.dart`, the ABI cases in `app_updates_test.dart`, the
  tablet edge-to-edge assertions and the `home-moment-share` control in
  `ui_layout_test.dart`.
* `scripts/verify_apk_font.py` on all four APKs, and the emulator smoke test
  (`scripts/smoke_install_apk.sh`) for install, launch, font load and an
  in-place update from 1.33.6.
