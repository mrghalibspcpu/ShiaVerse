Bundled SQLite books are unpacked here before a Flutter build:

```sh
python3 scripts/prepare_databases.py --output app/assets/databases
```

The expanded release corpus remains gitignored except for the replacement
books bundled with the APK: `mafatihdb-v4.db`,
`Sahifa_Sajjadiyya_full_runtime.sqlite3`,
`Sahifa_Alawiyya_Urdu_Honorifics_Final.sqlite`, and — from 1.32 — the
corrected `uyun_akhbar_al_rida_urdu.db`. Bundling Uyun lets the update replace
an existing downloaded copy in place instead of asking the reader to download
it again. The bundled copies are hash-pinned and
atomically replace older installed copies before readers open them. The
compressed hadith source remains `assets/shia-databases.zip`.
