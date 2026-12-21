# ShiaVerse 1.35.2 (versionCode 10061)

One bug, and it blanked the whole widget.

## What the plate showed

1.35.1 drew its frame, its title, its running clock and its refresh button — and
then nothing. No hadith, no date, no town, no weather. The layout was inflated,
so the static rows arrived; every string the provider writes was missing.

## Why

`MomentWidgetProvider.hijriLabel()` asked for the moon-sighting shift with
`SharedPreferences.getInt("flutter.widget_hijri_adjust", 0)`. Flutter's
`shared_preferences` writes every Dart `int` as a Java **long** (`putLong`), so
that call threw

```
java.lang.ClassCastException: java.lang.Long cannot be cast to java.lang.Integer
```

inside `paintOne`, before a single `setTextViewText` had been queued. The
provider aborted, the launcher kept the layout it inflated, and the plate stayed
empty. The same throw also killed the fifteen-minute tick chain, because
`onReceive` calls `refreshAll` before it re-arms the alarm.

The key is new in 1.35 — it is how the plate learns the reader's moon-sighting
shift for its own copy of the calendar — which is why 1.35.0 drew a full plate
and 1.35.1 did not.

## The fix

* `intPreference()` and `longPreference()` read whatever is actually stored —
  int, long, or the string form — instead of assuming the type.
* The weather timestamp, written the same way, is read through the same helper.
* `updateOne` is now a wrapper around `paintOne` with a `Throwable` catch that
  **always leaves a plate behind**: on any error it paints a minimal
  hadith-and-source plate (`paintEmergency`) and logs the cause. A widget may
  lose its dates and its links; it may not go blank.
* `refreshAll` guards each widget individually, so one bad widget can no longer
  stop the others — or the alarm tick that re-arms all of them.
* A plate that grows now holds more of a long narration: `maxLines` follows the
  scale factor (3–8 lines), so a four-cell-tall widget is not stuck at four.

## Verified

The 1.35.0 and 1.35.1 builds both passed every automated check; this one could
not, because the failure lives in a launcher's application of RemoteViews, which
no unit test reproduces. What the build does prove: the provider compiles, the
APK carries the same layouts and ids (`moment_text`, `moment_hijri`,
`moment_location`, `moment_weather`, `moment_clock`, `moment_reference`), and the
emergency path means the plate can only ever be *incomplete*, never empty.
