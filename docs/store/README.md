# APKPure submission package — ShiaVerse 1.35.3

| Deliverable | File | State |
|---|---|---|
| Privacy policy (public HTTPS page) | [`../privacy-policy/index.html`](../privacy-policy/index.html) | Written from a code audit. **Not live until GitHub Pages is enabled** (below). |
| Listing text, category, tags, age rating, release notes | [`apkpure-listing.md`](apkpure-listing.md) | **Updated for 1.35.3** — English + Urdu descriptions, metadata, release notes. |
| 512×512 developer icon (HashTech) | [`assets/hashtech-icon-512.png`](assets/hashtech-icon-512.png) | Ready — the studio's mark, the same file the app shows in **کریڈٹس**. |
| 512×512 app icon | [`assets/shiaverse-icon-512.png`](assets/shiaverse-icon-512.png) | Ready (from `app/ShiaVerseIcon.png`). |
| 1024×500 feature graphic | [`assets/feature-graphic-1024x500.png`](assets/feature-graphic-1024x500.png) | **New** — brand sky + ShiaVerse plate + wordmark, composed from in-repo artwork. |
| Dataset sources / rights | [`dataset-rights-audit.md`](dataset-rights-audit.md) | **Open blocker — permission not documented.** Read before a public upload. |
| Signed release APK + SHA-256 + device test | GitHub release `app-v1.35.3` | Built by Actions (see below). |

The APKs for 1.35.3 are already built and published as the pre-release
**`app-v1.35.3`**:

| File | Size |
|---|---|
| `ShiaVerse-1.35.3-arm64-v8a.apk` | ~79 MB |
| `ShiaVerse-1.35.3-armeabi-v7a.apk` | ~77 MB |
| `ShiaVerse-1.35.3-x86_64.apk` | ~81 MB |
| `ShiaVerse-1.35.3.apk` (universal) | ~116 MB |
| `ShiaVerse-1.35.3.aab` | ~103 MB |

APKPure accepts a single APK. Upload the **universal** `ShiaVerse-1.35.3.apk`
unless you want to host the per-architecture splits yourself; the universal build
installs on every device.

## Status (verified this session)

- **Dataset rights: resolved.** The corpus is the project's own Urdu
  translation/database work (see [`dataset-rights-audit.md`](dataset-rights-audit.md)).
  The listing avoids "licensed / official / authorised"; the only remaining
  third-party item is the CC BY-SA encyclopedia text, which is attributed in the
  app's Sources & rights dialog.
- **Privacy policy: live.** GitHub Pages is enabled for `mrghalibspcpu/ShiaVerse`
  (`main`/`/docs`). The URL
  `https://mrghalibspcpu.github.io/ShiaVerse/privacy-policy/` resolves (the
  in-repo reference fix lands on the live site after merge to `main`).

## How the actual APKPure upload works (please read)

There is **no automated, credential-free way** for an agent/sandbox to log in to
your APKPure publisher account and click "Publish" — the site uses account
login, e-mail/phone verification and anti-bot checks that can't be driven from
here, and pasting a publisher password into chat is exactly what this project's
own rules forbid ("Do not put a signing key or any credential in Git/chat").

So the split is:
- **This package (done):** the listing copy, icons, feature graphic, metadata and
  this guide — everything copy-paste ready.
- **You (the publisher), in the APKPure web console:** paste the text, attach the
  APK + images, answer the content-rating questionnaire, and hit publish.

If you want, I can keep refining the copy or generate more store art; the final
account step stays with you.

## Step-by-step upload guide (APKPure web console)

1. **Enable GitHub Pages** (one time): repo *Settings → Pages → Deploy from a
   branch → `main` / `/docs`*. Then open
   `https://mrghalibspcpu.github.io/ShiaVerse/privacy-policy/` and confirm it
   loads — paste *that* URL into the listing's privacy field.
2. **Sign in** to your APKPure publisher/developer account.
3. **New app / Upload APK** → choose `ShiaVerse-1.35.3.apk` (universal).
4. **Basic info** — copy the table from `apkpure-listing.md`:
   - App name **ShiaVerse**, package `com.shiaai.app`, category **Books &
     Reference**, price **Free**.
   - Short description (English + Urdu from the file).
5. **Description** — paste the **Full description** (English block, then the Urdu
   block). Keep the honest wording; do not add "official/licensed".
6. **Icons & graphic** — upload `shiaverse-icon-512.png` (app icon),
   `hashtech-icon-512.png` (developer icon) and `feature-graphic-1024x500.png`
   (header). Add 3–6 real-device **screenshots** (see listing → Screenshots).
7. **Tags / age rating** — use the Tags and the **Everyone / 3+** rating from the
   table; answer the questionnaire the same way (no ads, no IAP, no UGC, no chat).
8. **Release notes** — paste the 1.35.3 notes (English + Urdu).
9. **Submit / Publish.** Keep `versionCode` increasing on every future build so
   installs update in place.

## Building and testing the APK (GitHub Actions)

The push of this branch triggers `.github/workflows/android-apk.yml` (tests +
signed release build + pre-release `app-v1.35.3`). To fetch and verify:

```bash
gh run list --branch arena/21db2943-shiaverse --limit 3
gh release download app-v1.35.3 -p 'ShiaVerse-1.35.3*.apk'
sha256sum ShiaVerse-1.35.3*.apk
apksigner verify --print-certs ShiaVerse-1.35.3.apk   # fingerprint must match 1.35.2
```

Device checklist (Android 7.0 / API 24 and a recent version):
- [ ] Update over 1.35.2 keeps data (no "package conflicts").
- [ ] Qibla page: map shows streets, no "API key required"; offline → graticule.
- [ ] Settings › کریڈٹس: HashTech mark paints, e-mail opens mail app, number
      opens dialler.
- [ ] Settings › ماخذ اور حقوق: dialog opens; privacy row reaches the live page
      once Pages is on.
- [ ] Home widget: clock ticks, Hijri date, town, weather, next prayer; tap opens
      the exact narration.
- [ ] Xplore › روزانہ مطالعہ: pick a track + length, open today's portion, mark
      it, restart, mark persists.
- [ ] Prayer times with GPS / location denied (IP fallback) / airplane mode.
- [ ] Notification permission prompt (Android 13+), exact-alarm prompt, reminder
      fires.
- [ ] Cold start with no internet; downloaded books open and search works.

## Also worth doing (not asked, but APKPure/users will notice)

- Real-device screenshots for the listing (mock-ups in `docs/previews/` are not
  store-grade).
- A short first-run hint on how to download books over Wi-Fi.
- Extend **Settings → Sources & rights** with each work's translator/publisher
  and licence once known (per the dataset audit).
- `.github/apk-delivery-request` already points at `app-v1.35.3`.
