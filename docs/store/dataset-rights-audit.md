# Content provenance and rights — honest audit

**Status: the corpus is the project's own work.** The hadith, Quran, Mafatih,
Sahifas, Nahj al-Balagha, fatawa and encyclopedia text shipped in ShiaVerse is
the team's **own Urdu translation and database work**, compiled from scratch —
not extracted from any third-party publisher's packaged app. The classical
Arabic source texts are public domain; the Urdu translations, compilation and
editorial apparatus are ShiaVerse's own copyrighted work.

This file records what is still third-party and how it is attributed, so the
store listing and the in-app **Sources & rights** dialog stay accurate. It is not
legal advice.

## What is the project's own

| Dataset | Provenance | Rights |
|---|---|---|
| Quran text + Urdu translation + tafsir notes (`quran.db`, 6,236 verses) | ShiaVerse's own Urdu rendering of the Quran. | Project's own translation; Arabic mushaf text is public domain. |
| 14 hadith books (Al-Kafi, Tahdhib, Faqih, Wasa'il, Kamal al-Din, Khisal, Ma'ani al-Akhbar, Thawab, Tawhid, Mizan al-Hikmah, Ghurar al-Hikam, Hidayat al-Ilm, Hikmat-nama Rasul, Hikmat-nama Imam Husain) | ShiaVerse's own Urdu translation and database build. | Project's own translation/compilation. |
| Mafatih al-Jinan (`mafatihdb-v4.db`) | Project build. | Own work; Arabic duas public domain, Urdu is the project's. |
| Six Sahifas (Sajjadiyya, Baqariyya, Fatimiyya, Mahdiyya, Razaviyya, Alawiyya) | Project build. | Own work. |
| Nahj al-Balagha (`nahjul_balagha.db`) | Project build (Urdu translation/footnotes). | Own work; Sayyid al-Radi's Arabic compilation is public domain. |
| Marja fatawa (Khamenei, Sistani) | Collected from the official office sites; each row stores `source_url`, `retrieved_at`, a SHA-256 and a "verbatim" note. | Official office publications. Keep the visible attribution and source links; the app's rights panel states the Urdu is this project's own rendering, free, ad-free, and removable on request. |

## What is still third-party (attribute it)

| Source | Used for | Licence / obligation |
|---|---|---|
| Urdu Wikipedia + WikiShia (ویکی شیعہ) | The Twelver Shia encyclopedia (`athna_ashari_encyclopedia.db`); each section keeps its source page revision and references. | Wikipedia text is **CC BY-SA** (plus GFDL on older text); WikiShia's own licence must be read on its site. Meet the conditions: attribution, link to licence, share-alike for the text. Confirm WikiShia's licence before publishing, and keep the in-app credits screen with page links and licence names. |
| Esri World Street Map; OpenStreetMap Germany | Qibla street map tiles. | OSM data is **ODbL** (© OpenStreetMap contributors); Esri tiles carry Esri terms. Attribution is shown on the map card. |
| `adhan_dart` (prayer-time maths) and other pub.dev packages | Prayer times, compass, notifications, etc. | Open-source; list each in the app credits and honour its licence. |
| Icon / logo | User-supplied ShiaVerse plate (`app/ShiaVerseIcon.png`). The earlier `tasneemlogo.png` is removed from the repo. | Project/owner artwork. |

## Listing guardrails

- Do **not** describe the app as "official", "licensed" or "authorised" unless a
  document proves it. The corpus is the project's own work; only the encyclopedia
  text carries a third-party (CC BY-SA) licence that must be attributed.
- Keep the in-app **Settings → Sources & rights** dialog listing each work and its
  provenance, and the encyclopedia's CC BY-SA attribution, accurate on every
  release.
