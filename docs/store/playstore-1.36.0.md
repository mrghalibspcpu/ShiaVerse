# Google Play submission — ShiaVerse 1.36.0 (Play Store edition AAB)

**Signing — done (26 Dec 2026).** A private upload key was generated for this
app and stored in this repository's GitHub Actions secrets
(`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`,
`ANDROID_KEY_PASSWORD`; alias `shiaverse-upload`). Its certificate SHA-256
fingerprint is
`9B:99:88:6C:F2:70:2F:62:05:11:FC:F0:B1:2C:DD:01:90:AC:98:C1:C8:1F:61:6F:22:BB:1D:C6:35:29:50:3C`.
Every release build (APKPure APKs and the Play AAB alike) is signed with it
whenever those secrets are present; the checked-in public CI key is only the
fallback for builds without secrets. The keystore itself is **not** in git —
the owner holds the only backup copy outside the repository. Losing it means
asking Google support to reset the upload key (possible with Play App Signing
enrolled, but slow), so keep that backup safe. To rotate the key later:
generate a new one, replace the four secrets, and rebuild. Enrol in
**Play App Signing** (Play Console → Setup) so Google holds the final
distribution key; the upload key only has to pass the door.

| Field | Value |
|---|---|
| App name | **ShiaVerse** |
| Package | `com.shiaai.app` (identical to the APKPure APK — do not change) |
| Version | 1.36.0 (versionCode 10063) |
| Min Android | 7.0 (API 24) |
| Category | **Books & Reference** |
| Price | Free — no ads, no in-app purchases |
| Privacy policy URL | `https://mrghalibspcpu.github.io/ShiaVerse/privacy-policy/` (live from `main`/`/docs`) |
| Developer | **HashTech** — Syed Sakhir Hashmi |
| Developer e-mail / phone | `sshaashmi@gmail.com` / `+923046980280` |
| App icon (512×512) | `assets/shiaverse-icon-512.png` |
| Feature graphic (1024×500) | `assets/feature-graphic-1024x500.png` |
| File to upload | `ShiaVerse-1.36.0-playstore.aab` (**not** the plain `ShiaVerse-1.36.0.aab` name used before 1.36) |

## One codebase, two editions — what differs and why

| | APKPure / direct build (`apkpure` flavor) | Google Play build (`playstore` flavor) |
|---|---|---|
| Sada-e-Quran «تلاوت سنیں» | Present, exactly as 1.35.3 | **Removed whole** — no button, no page, no streaming audio |
| دینی مسائل (fatawa downloads) | Present (Sistani, Najafi) | **Removed** — not shown in Xplore, search filters, or Download Manager; the app never fetches a fatawa file. The Xplore wedge now carries **روزانہ مطالعہ** instead |
| Self-updater (GitHub APK download + install) | Present | **Removed** — code not compiled in, no `REQUEST_INSTALL_PACKAGES`; Play delivers updates |
| `SCHEDULE_EXACT_ALARM`, `USE_FULL_SCREEN_INTENT` | Declared, asked at runtime | **Not declared** — prayer reminders use ordinary notifications; the app never asks for them |
| Background location | Never used | Also stripped from plugin manifests (`ACCESS_BACKGROUND_LOCATION`, `FOREGROUND_SERVICE_LOCATION`) as defence in depth |
| Hadith books | **12** (ثواب الاعمال and عقاب الاعمال are separate books) | **12** (same split) |
| Everything else | Quran, Mafatih + 6 Sahifas, Nahj al-Balagha, encyclopedia, prayer times, Qibla, tasbeeh, calendar, crescent, widget, search, bookmarks, notes | **Identical** |

The already-published APKPure 1.35.3 file is untouched and keeps running
exactly as before; different signature lineage (Play re-signs with Google's
distribution key) only means a Play install cannot silently overwrite an
APKPure install on the same phone — the reader installs Play once and
re-downloads books there, same as a fresh install.

Thawab/Iqab note: the published `swab.db` file was **not** changed. It always
contained both chapters (cid 2 = ثواب الاعمال, cid 3 = عقاب الاعمال); the app
now presents the second chapter as its own book. Downloads, bookmarks and
search keep working with the same database file.

## Upload steps (Play Console)

1. **Create app** — name `ShiaVerse`, default language English, Category
   *Books & Reference*, free. Answer: app contains no ads, offers no
   purchases/subscriptions.
2. **Upload key** (already set up in GitHub secrets — see signing above), then in
   *Release → Production → Create release* upload
   `ShiaVerse-1.36.0-playstore.aab`. Leave Play App Signing on.
3. **Store listing** — paste the texts below; upload the icon, feature
   graphic and 3–6 real screenshots (home, Quran, a hadith book, prayer
   times, Qibla).
4. **App content** — complete every section:
   - *Privacy policy*: the URL above.
   - *App access*: no login/account required — "All functionality is
     available without special access."
   - *Ads*: No. *In-app purchases*: No. *News app*: No.
   - *Target audience*: not directed at children (select 13+ and older
     audiences only). *Government affiliation*: No.
   - *Content rating*: complete the questionnaire as **Everyone / 3+** —
     no violence, sexual content, gambling, drugs, user-generated content,
     chat, or location sharing is offered. The app shows religious texts,
     including historical narrations in a scholarly context.
   - *Data safety*: answer exactly per the table below.
   - *Permissions declaration (Location)*: foreground location is a core
     feature below — submit the declaration text below.
5. **Release notes** — paste the 1.36.0 notes below.
6. Submit for review. Expected review focus: location permission purpose
   and the book-download behaviour (databases fetched from the project's
   GitHub releases, SHA-256 verified before use — content files only, no
   executable code is downloaded or run).

## Data safety — answer exactly this

The app has **no account, no ads, no analytics and no third-party SDK**;
the developer operates no server. Data handling:

| Data type | Collected? | Shared? | Purpose | Notes for the form |
|---|---|---|---|---|
| Precise location | **Yes** | **Yes** | App functionality | Only when the reader taps *use my location* (prayer times / Qibla). Coordinates are sent to OpenStreetMap Nominatim / BigDataCloud to name the place. Never sold, never used for ads. |
| Approximate location | **Yes** | **Yes** | App functionality | IP-based city estimate (ipapi.co / ipwho.is) only when no GPS fix and no location permission. |
| Personal info / financial / health / messages / photos / contacts / browsing | No | No | — | The app never requests contacts, camera, microphone, photos, SMS or advertising ID. |
| App activity, app info & performance, device IDs | No | No | — | Bookmarks, notes, reading positions and settings never leave the phone. A random anonymous ID shown in Settings is created and kept **only on the device**; it is never transmitted. |

Encrypted in transit: Yes (HTTPS only; `usesCleartextTraffic=false`).
Data deletion: uninstalling or clearing app storage deletes everything;
answer accordingly ("Users can request deletion" via the support e-mail,
and in-app deletion path = Android Settings → Apps → ShiaVerse → Storage →
Clear data).

## Location permission declaration (paste into Play Console)

> ShiaVerse calculates Islamic prayer times and the Qibla direction for the
> user's own location. Location is requested in the foreground only, only
> after the user explicitly taps "use my location", and is used solely for
> these on-device calculations (plus naming the found place via
> OpenStreetMap/BigDataCloud). There is no background location, no
> advertising use, and no sale or sharing for marketing. If permission is
> denied the user picks a city manually and all reading features keep
> working offline.

## Listing copy

### Short description (≤ 80 chars)

**English:** Offline Shia library: Quran, Nahj al-Balagha, hadith, prayer times, Qibla, daily study.

**اردو:** آف لائن شیعہ لائبریری: قرآن، نہج البلاغہ، احادیث، نماز کے اوقات، قبلہ اور روزانہ مطالعہ۔

### Full description (English)

**ShiaVerse** is a free, offline-first Shia study library for Android with a
full Urdu interface: the Quran, Nahj al-Balagha, twelve hadith books, duas
and reference works, together with daily utilities — prayer times, a Qibla
compass, a tasbeeh counter, the Islamic calendar, and a home-screen widget
that shows the "Hadith of the moment."

**What's inside**
- **Quran** — all 114 surahs and 6,236 verses with Urdu translation and
  tafsir notes, Mushaf view and in-place jumps.
- **Nahj al-Balagha** — sermons, letters and wise sayings with Urdu
  translation, footnotes and introductions.
- **Twelve hadith books** — Al-Kafi, Al-Khisal, Man La Yahduruhu al-Faqih,
  Kamal al-Din, Ma'ani al-Akhbar, Thawab al-A'mal, Iqab al-A'mal, Kitab
  al-Tawhid, Ghurar al-Hikam, Wasilat al-Hikam (Hidayat al-Ilm),
  Hikmat-nama Imam Husain (a) and Uyun Akhbar al-Rida (a).
- **Mafatih al-Jinan**, the **six Sahifas** (Sajjadiyya, Alawiyya,
  Fatimiyya, Baqariyya, Razaviyya, Mahdiyya) and a **Twelver Shia
  encyclopedia**.
- **One search** across the installed books, plus bookmarks, notes and
  reader themes.
- **روزانہ مطالعہ (Daily study)** — an equal-portion reading plan through
  any book, with a streak counter.
- **Prayer times** by the Jafari/Leva method with local reminders, Hijri
  calendar, crescent_moon sighting helper, Qibla compass with street map,
  and a tasbeeh counter.
- **Home-screen widget** — "Hadith of the moment" every 15 minutes with a
  live clock, Hijri date, town and next prayer; tap it to open the exact
  narration.
- **Share poster** — turn any verse or narration into a 1080×1350 image.

**Internet — what needs it**
- Large book databases are not packed inside the bundle. Download the ones
  you want once (Wi-Fi recommended); each file is SHA-256 verified. Every
  book is optional.
- After download, reading and searching work fully offline.
- The Qibla street map, place-name lookup, city search and IP location
  fallback use the internet. Prayer times and Qibla bearing are calculated
  on the phone.

**Privacy**
No account, no ads, no analytics, no in-app purchases. Bookmarks, notes
and settings stay on your phone. Location is optional and foreground-only.
See the privacy policy in the listing.

Texts and translations are provided for reading and reference. Compass
accuracy depends on your phone's magnetometer — calibrate it (figure-8
motion) if the direction looks off.

### اردو خلاصہ

**شیعہ ورس (ShiaVerse)** ایک مفت، آف لائن شیعہ مطالعاتی لائبریری ہے: قرآنِ
کریم اردو ترجمے کے ساتھ، نہج البلاغہ، بارہ کتبِ احادیث (الکافی، الخصال، من
لایحضرہ الفقیہ، کمال الدین، معانی الاخبار، ثواب الاعمال، عقاب الاعمال، کتاب
التوحید، غرر الحکم، وسیلۃ الحکم، حکمت نامہ امام حسین(ع)، عیون اخبار الرضا(ع))،
مفاتیح الجنان و چھ صحائف، اور اثنا عشری انسائکلوپیڈیا — ساتھ میں جعفری نماز کے
اوقات، قبلہ نما، تسبیح، اسلامی تقویم، چاند کی رویت، حدیثِ وقت ویجٹ اور روزانہ
مطالعہ کا منصوبہ۔ کتابیں ایک بار انٹرنیٹ سے ڈاؤن لوڈ کرنے کے بعد آف لائن پڑھی
اور تلاش کی جا سکتی ہیں۔ کوئی اکاؤنٹ، اشتہار یا خریداری نہیں۔

### Release notes — 1.36.0

**English**
> ShiaVerse 1.36.0 for Google Play. Twelve hadith books now — Thawab
> al-A'mal and Iqab al-A'mal are separate books. This Play edition focuses
> on reading: the full library, daily-study plans, prayer times with
> reminders, Qibla, tasbeeh, Hijri calendar and the home widget. Updates
> are delivered by Google Play.

**اردو**
> شیعہ ورس 1.36.0 — Google Play ایڈیشن۔ اب احادیث کی بارہ کتب: ثواب الاعمال
> اور عقاب الاعمال الگ الگ کتابیں ہیں۔ یہ ایڈیشن مطالعے پر مرکوز ہے: مکمل
> لائبریری، روزانہ مطالعہ، نماز کے اوقات و یاددہانی، قبلہ نما، تسبیح، اسلامی
> تقویم اور ہوم ویجٹ۔ اپ ڈیٹ Google Play خود فراہم کرتا ہے۔

## Pre-publish QA on a real phone (Play AAB)

- [ ] Fresh install → home shows «۱۲ کتبِ احادیث»; Hadith shelf lists 12 cards.
- [ ] Quran screen has **no** «تلاوت سنیں» button.
- [ ] Xplore wedge reads «روزانہ مطالعہ»; no دینی مسائل anywhere (Xplore menu, search filters, daily-study picker).
- [ ] Data/download screen shows no فتاویٰ group; «تمام کتب ڈاؤن لوڈ کریں» completes.
- [ ] Thawab card opens only ثواب chapters; Iqab card opens only عقاب chapters; search finds both correctly.
- [ ] Settings → اپ ڈیٹ shows the installed version and the Play note, **no** check button.
- [ ] Prayer alerts: allow notifications → reminder fires heads-up (no full-screen takeover); deny location → manual city + IP fallback still work.
- [ ] Airplane mode after downloads: every book opens and searches offline.
- [ ] Permission list in Android Settings shows only Notifications + Location (no Install apps / Alarms entries).
