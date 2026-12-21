# ShiaVerse 1.35.3 (versionCode 10062)

One bug, and it blanked the whole widget. This release closes it for good.

## What the plate showed

1.35.1 drew its frame, its title `حدیثِ وقت`, a clock that ran, and its refresh
button — and then nothing. No hadith, no date, no town, no weather, no next
prayer. The layout was inflated, so the static rows arrived; every string the
provider writes was missing.

## Why

`MomentWidgetProvider.hijriLabel()` asked for the reader's moon-sighting shift
with

```kotlin
shared.getInt("flutter.widget_hijri_adjust", 0)
```

Flutter's `shared_preferences` stores every Dart `int` through `putLong`, so the
stored value is a `java.lang.Long` and `getInt` threw

```
java.lang.ClassCastException: java.lang.Long cannot be cast to java.lang.Integer
```

That throw sat **before** the first `setTextViewText` in the update path, so the
`RemoteViews` was never handed to the launcher at all: the launcher kept the
layout it had inflated, which is exactly the plate the screenshot shows — clock
ticking, everything the app writes missing. The same throw also killed the
fifteen-minute tick chain, because `onReceive` refreshes before it re-arms the
alarm.

The key is new in 1.35 — it is how the plate learns the reader's moon-sighting
shift for the app's own copy of the calendar — which is why 1.35.0 drew a full
plate and 1.35.1 did not.

## The fix

* **Every preference is read as the type it actually has.** `intPreference()`,
  `longPreference()` and `stringPreference()` try the expected type and fall back
  to the stored one, so a Flutter-written `long` no longer throws. The
  moon-sighting shift and the weather timestamp both go through them.
* **Each reading stands alone.** The hadith is written first, then the next
  prayer, the Islamic date, the town, the weather and the Gregorian day are each
  taken inside their own guard: a line that cannot be read disappears, it does
  not take the plate with it.
* **A failure still leaves a plate.** `updateOne` is a wrapper around `paintOne`
  with a `Throwable` catch that paints a minimal hadith-and-source plate
  (`paintEmergency`) and logs the cause under the `ShiaVerse` tag. A widget may
  lose its dates and its links; it may not go blank.
* **`refreshAll` guards each widget separately**, so one bad widget cannot cost
  the others — or the tick that re-arms this one — their turn.
* The 1.35.2 `setMaxLines` call through `RemoteViews.setInt` is gone: layouts
  already cap the lines, and that call is not worth a launcher-side
  `ActionException` on a newer Android.

## Installing

Same `applicationId` (`com.shiaai.app`), same signing key, same stored data:
`versionCode` 10061 → 10062, so this installs straight over 1.35.1/1.35.2 and
keeps every book, bookmark and reading position.

The plate repaints by itself after the update (`ACTION_MY_PACKAGE_REPLACED`), on
the next fifteen-minute tick, and when you tap the refresh button on the widget.
If a phone still shows an old empty cell, remove the widget and add **حدیثِ وقت**
again from the launcher's widget list — that always starts from a fresh plate.
