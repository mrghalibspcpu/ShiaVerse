Bundled SQLite books are unpacked here before a Flutter build:

```sh
python3 scripts/prepare_databases.py --output app/assets/databases
```

The expanded release corpus remains gitignored except for the replacement
books bundled with the APK: `mafatihdb-v4.db`,
`Sahifa_Sajjadiyya_full_runtime.sqlite3`,
`Sahifa_Alawiyya_Urdu_Honorifics_Final.sqlite`, `sahifa_fatimiyya.db`,
`sahifa_baqariyya.db`, `sahifa_razaviyya.db`, `sahifa_mahdiyya.db`, and
the updated `uyun_akhbar_al_rida_urdu.db`. Bundling these lets updates install
the four new Sahifas immediately offline and replace older Uyun copies in place
without asking the reader to download them again. The bundled copies are
hash-pinned and atomically replace older installed copies before readers open
them. The compressed hadith source remains `assets/shia-databases.zip`, and the
3,894-article WikiShia `athna_ashri_encyclopedia.db.gz` is downloaded on demand
from the `databases-v2` release.
