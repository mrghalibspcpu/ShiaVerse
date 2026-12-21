# The launcher widget — a plate that fits the cell (1.24)

The home-screen widget is the app's smallest surface: one hadith, its
reference, and a button that asks for the next one. It is drawn entirely in
Android drawables and filled by `MomentWidgetProvider`, so it works without
the app running and without a network.

> **Since 1.34** the plate is **حدیثِ وقت**: the provider reads the hadith books
> on the phone (`hakam.db`, `hidaya.db`, then the app's cache), never
> `quran.db`, and a self-re-arming `AlarmManager` tick gives it a new narration
> **every 15 minutes** — the platform's own `updatePeriodMillis` cannot go below
> 30 minutes, so that value is only the fallback. The tick is re-armed after a
> reboot and after an app update.
>
> **Since 1.35** the plate is a window on the app: a `TextClock` for the time,
> the app's own Islamic calendar for the date (four hundred days published,
> with a parity-checked Umm al-Qura fallback), the town and the weather from
> the reading the app last fetched (hidden after ninety minutes), the Gregorian
> day and the next prayer — and a tap on the narration opens ShiaVerse on that
> exact line (`shiaai://reader?book=…&record_id=…`). Both plates show the date;
> the compact one keeps it on the weather line. See
> [`shiaverse-1-35-update.md`](shiaverse-1-35-update.md).


## Two plates, one provider

The launcher tells a widget how much room it has
(`AppWidgetManager.getAppWidgetOptions`). The provider cuts the plate to fit:

| Cell | Layout | What it shows |
|------|--------|---------------|
| tall (≥ 170 dp) | `res/layout/moment_widget.xml` | the clock, the Hijri and Gregorian dates, the narration, the town, the weather, the next prayer, the reference |
| short (< 170 dp) | `res/layout/moment_widget_small.xml` | the clock, the narration, the date, the town, the weather, the reference |

Both layouts carry the same view ids (`moment_root`, `moment_text`,
`moment_reference`, `moment_refresh`, `moment_next_prayer`, `moment_hijri`,
`moment_clock`, `moment_day`, `moment_location`, `moment_weather`), so
one update fills either of them and nothing else in the provider has to know
which plate it is painting. The widget may be resized down to a single row of
text (`minResizeWidth`/`minResizeHeight`); the size it gets when it is added
has not changed.

## The 3D plate

The widget is not a flat card any more. `moment_widget_background.xml` is a
layer-list that stacks five pieces of the same object:

1. the shadow the plate casts on the wallpaper,
2. the steel of the plate itself (a diagonal gradient),
3. the light falling along its top edge,
4. the shadow gathering under it,
5. the gold rim.

The amber **lens** badge (`moment_widget_lens.xml`) and the round **refresh
knob** (`moment_widget_button.xml`) are drawn the same way: a radial gradient
for the material, a lighter radial gradient for the light on it, and a rim.
The next prayer sits in a sunk chip (`moment_widget_chip.xml`).

## The next prayer

The app writes the next prayer and the Hijri date into its own preferences
(`widget_next_prayer`, `widget_hijri` in
`app/lib/services/prayer_controller.dart`), and the widget reads them from the
same file. The plate on the home screen therefore shows the time the card in
the app shows, and the two can never disagree. The controller writes them only
when the next prayer actually changes, not on every tick of the clock.
