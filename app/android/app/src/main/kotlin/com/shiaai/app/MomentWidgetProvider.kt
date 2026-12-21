package com.shiaai.app

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.database.sqlite.SQLiteDatabase
import android.net.Uri
import android.os.Build
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import java.io.File
import java.util.Calendar
import kotlin.random.Random

/** **حدیثِ وقت** on the launcher: one hadith, with the day it belongs to.
 *
 * The plate is a small window on the app, not a picture of one:
 *
 *  * the clock is a `TextClock`, so it ticks by itself without waking anything;
 *  * the Islamic date is looked up in the four hundred days of the app's own
 *    lunar calendar that the app publishes, and computed here only when that
 *    list has run out (a phone that has not opened the app for over a year);
 *  * the town and the weather come from the readings the app itself fetched,
 *    and a reading older than ninety minutes is dropped rather than shown as
 *    if it were current;
 *  * the next prayer is the one the app calculated and is counting down to;
 *  * the narration is a real row of a real hadith book on the phone, and it
 *    carries that row's identity — so tapping it opens ShiaVerse on the very
 *    page and the very line the plate is showing, not on the home screen.
 *
 * The narration is read from the hadith books on the phone (Ghurar al-Hikam,
 * Waseelat al-Hikmah, and the cache the app writes after it has opened them).
 * Quran verses are deliberately never used here: this plate is a hadith.
 * Built-in narrations are only the last resort, for a phone that has not
 * downloaded a hadith book yet — and they open the book itself, not a line.
 *
 * Android's own AppWidget period cannot go below 30 minutes, so the fifteen
 * minute cadence is an AlarmManager tick that re-arms itself — including after
 * a reboot and after the app is updated. */
class MomentWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { updateOne(context, manager, it, stable = true) }
        scheduleNext(context)
    }

    override fun onEnabled(context: Context) {
        super.onEnabled(context)
        scheduleNext(context)
    }

    override fun onDisabled(context: Context) {
        super.onDisabled(context)
        cancelTick(context)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: android.os.Bundle,
    ) {
        super.onAppWidgetOptionsChanged(context, manager, appWidgetId, newOptions)
        // Re-select the compact/full RemoteViews immediately after a resize;
        // otherwise launchers keep showing a layout sized for the old bounds.
        updateOne(context, manager, appWidgetId, stable = false)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            ACTION_REFRESH -> refreshAll(context)
            // The fifteen-minute tick: a new hadith, then arm the next one.
            ACTION_TICK -> {
                refreshAll(context)
                scheduleNext(context)
            }
            // A reboot or an app update drops every pending alarm.
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED -> {
                refreshAll(context)
                scheduleNext(context)
            }
        }
    }

    private fun updateOne(context: Context, manager: AppWidgetManager, id: Int, stable: Boolean) {
        try {
            paintOne(context, manager, id, stable)
        } catch (error: Throwable) {
            // 1.35.1 shipped a plate that drew its static rows and nothing else:
            // `SharedPreferences.getInt` on a value Dart had written as a long
            // threw, and every action after it was lost. A widget must never go
            // quiet like that again — an unreadable preference now costs one
            // reading of the day, not the whole hadith.
            android.util.Log.w("ShiaVerse", "moment widget update failed", error)
            try {
                paintEmergency(context, manager, id)
            } catch (_: Throwable) {
                // Nothing left to try; the launcher keeps its last plate.
            }
        }
    }

    /// The smallest plate that is still a plate: a narration and its source,
    /// with no sizes, no dates and no links to go wrong.
    private fun paintEmergency(context: Context, manager: AppWidgetManager, id: Int) {
        val views = RemoteViews(context.packageName, R.layout.moment_widget_small)
        val quote = fallbackMoments.first()
        views.setTextViewText(R.id.moment_text, quote.text)
        views.setTextViewText(R.id.moment_reference, quote.reference)
        views.setOnClickPendingIntent(
            R.id.moment_root,
            PendingIntent.getActivity(
                context,
                id + 1000,
                Intent(context, MainActivity::class.java),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            ),
        )
        manager.updateAppWidget(id, views)
    }

    private fun paintOne(context: Context, manager: AppWidgetManager, id: Int, stable: Boolean) {
        // The launcher tells the widget how much room it has. A cell shorter
        // than a full row of text gets the compact plate.
        val options = manager.getAppWidgetOptions(id)
        val minHeight = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0)
        val minWidth = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
        val compact = (minHeight in 1 until 170) || (minWidth in 1 until 210)
        // Everything on the plate grows with the plate. A widget the reader has
        // dragged out to four cells wide should not keep two-cell type, and one
        // squeezed to two should not overflow its frame: one factor, taken from
        // both dimensions, multiplies every size below.
        val scale = widgetScale(minWidth, minHeight)
        val views = RemoteViews(
            context.packageName,
            if (compact) R.layout.moment_widget_small else R.layout.moment_widget,
        )
        val moments = loadMoments(context, compact)
        if (moments.isEmpty()) return
        // Stable inside one fifteen-minute slot (a re-layout keeps the same
        // narration), a new one on every tick of the clock.
        val seed = if (stable) System.currentTimeMillis() / SLOT_MS + id * 31L else System.nanoTime()
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val key = "quote_$id"
        val previous = prefs.getInt(key, -1)
        var selected = Random(seed.toInt()).nextInt(moments.size)
        if (selected == previous) selected = (selected + 1) % moments.size
        prefs.edit().putInt(key, selected).apply()
        val quote = moments[selected]

        views.setTextViewText(R.id.moment_text, quote.text)
        views.setTextViewText(R.id.moment_reference, quote.reference)
        views.setTextViewTextSize(
            R.id.moment_text,
            TypedValue.COMPLEX_UNIT_SP,
            quoteTextSizeSp(quote.text.length, compact) * scale,
        )
        // The clock is the plate's second headline, not a caption: it runs with
        // seconds and it is set above the title.
        views.setTextViewTextSize(
            R.id.moment_clock,
            TypedValue.COMPLEX_UNIT_SP,
            (if (compact) 17f else 22f) * scale,
        )
        val small = (if (compact) 9.5f else 10f) * scale
        listOf(
            R.id.moment_reference,
            R.id.moment_hijri,
            R.id.moment_day,
            R.id.moment_location,
            R.id.moment_weather,
            R.id.moment_next_prayer,
        ).forEach { view ->
            views.setTextViewTextSize(view, TypedValue.COMPLEX_UNIT_SP, small)
        }

        // Everything else on the plate is the app's own reading of the day, and
        // each reading stands alone: a preference this build cannot read costs
        // its own line, never the hadith. (The narration is already set above,
        // and 1.35.1 is the reason this is written this way — one unreadable
        // number there took the whole plate.)
        val shared = context.getSharedPreferences(FLUTTER_PREFS, Context.MODE_PRIVATE)
        val nextPrayer = stringPreference(shared, "$FLUTTER_PREFIX$KEY_NEXT_PRAYER")
        val hijri = runCatching { hijriLabel(shared) }.getOrDefault("")
        val town = stringPreference(shared, "$FLUTTER_PREFIX$KEY_LOCATION")
        val weather = runCatching { weatherLine(shared) }.getOrDefault("")
        val gregorian = runCatching { gregorianLine() }.getOrDefault("")

        views.setTextViewText(R.id.moment_next_prayer, nextPrayer)
        views.setTextViewText(R.id.moment_hijri, hijri)
        views.setTextViewText(R.id.moment_location, town)
        views.setTextViewText(R.id.moment_weather, weather)
        views.setTextViewText(R.id.moment_day, gregorian)

        // A compact cell has no room for the full strip: it keeps the weather
        // and hides the row of chips, which the full plate shows.
        views.setViewVisibility(
            R.id.moment_next_prayer,
            if (compact || nextPrayer.isEmpty()) View.GONE else View.VISIBLE,
        )
        // The date stays on both plates: it is the first thing a reader looks
        // for, and a compact cell has room for it on the weather line.
        views.setViewVisibility(
            R.id.moment_hijri,
            if (hijri.isEmpty()) View.GONE else View.VISIBLE,
        )
        views.setViewVisibility(
            R.id.moment_location,
            if (town.isEmpty()) View.GONE else View.VISIBLE,
        )
        views.setViewVisibility(
            R.id.moment_weather,
            if (weather.isEmpty()) View.GONE else View.VISIBLE,
        )
        views.setViewVisibility(
            R.id.moment_day,
            if (compact || gregorian.isEmpty()) View.GONE else View.VISIBLE,
        )

        val refreshIntent = Intent(context, MomentWidgetProvider::class.java).apply { action = ACTION_REFRESH }
        views.setOnClickPendingIntent(
            R.id.moment_refresh,
            PendingIntent.getBroadcast(context, id, refreshIntent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        )
        // Tapping the narration opens the app on that narration. The link is the
        // one the app already answers (`shiaai://reader?book=…&record_id=…`), so
        // the reader lands on the same line they were just reading on the home
        // screen — same book, same chapter, same page.
        views.setOnClickPendingIntent(R.id.moment_text, openIntent(context, id, quote))
        views.setOnClickPendingIntent(R.id.moment_root, openIntent(context, id, quote))
        manager.updateAppWidget(id, views)
    }

    /// Yesterday's plate had a plain `MainActivity` intent; today's carries the
    /// narration's address. A fallback line has no address, and opens the app.
    private fun openIntent(context: Context, id: Int, quote: Moment): PendingIntent {
        val link = quote.link
        val intent = Intent(context, MainActivity::class.java)
        if (link != null) {
            intent.action = Intent.ACTION_VIEW
            intent.data = Uri.parse(link)
        }
        return PendingIntent.getActivity(
            context,
            id + 1000,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    /// `جمعہ، 20 دسمبر` — the plain civil day, so the plate always has a date
    /// even on a phone that has no Hijri list yet.
    private fun gregorianLine(): String {
        val calendar = Calendar.getInstance()
        val days = arrayOf("اتوار", "پیر", "منگل", "بدھ", "جمعرات", "جمعہ", "ہفتہ")
        val months = arrayOf(
            "جنوری", "فروری", "مارچ", "اپریل", "مئی", "جون",
            "جولائی", "اگست", "ستمبر", "اکتوبر", "نومبر", "دسمبر",
        )
        val day = calendar.get(Calendar.DAY_OF_MONTH)
        val weekday = days[calendar.get(Calendar.DAY_OF_WEEK) - 1]
        val month = months[calendar.get(Calendar.MONTH)]
        return "$weekday، $day $month"
    }

    /// The Islamic date: the app's own calendar first, the built-in one only
    /// when that list has aged out.
    private fun hijriLabel(shared: android.content.SharedPreferences): String {
        val adjust = intPreference(shared, "$FLUTTER_PREFIX$KEY_HIJRI_ADJUST", 0)
        val raw = stringPreference(shared, "$FLUTTER_PREFIX$KEY_HIJRI_DAYS")
        val start = stringPreference(shared, "$FLUTTER_PREFIX$KEY_HIJRI_START")
        if (raw.isNotEmpty() && start.isNotEmpty()) {
            try {
                val parts = start.split("-")
                if (parts.size == 3) {
                    val calendar = Calendar.getInstance()
                    val today = HijriCalendar.julianDayNumber(
                        calendar.get(Calendar.YEAR),
                        calendar.get(Calendar.MONTH) + 1,
                        calendar.get(Calendar.DAY_OF_MONTH),
                    )
                    val startDay = HijriCalendar.julianDayNumber(
                        parts[0].toInt(),
                        parts[1].toInt(),
                        parts[2].toInt(),
                    )
                    val index = today - startDay
                    val list = JSONArray(raw)
                    if (index in 0 until list.length()) {
                        val label = list.optString(index, "")
                        if (label.isNotEmpty()) return label
                    }
                }
            } catch (_: Exception) {
                // A damaged list is no reason to show no date at all.
            }
        }
        return HijriCalendar.label(System.currentTimeMillis(), adjust)
    }

    /// `27°  صاف` — or nothing, when the app's last reading is too old to pass
    /// off as the current weather.
    private fun weatherLine(shared: android.content.SharedPreferences): String {
        val temperature = stringPreference(shared, "$FLUTTER_PREFIX$KEY_TEMPERATURE")
        if (temperature.isEmpty()) return ""
        val at = longPreference(shared, "$FLUTTER_PREFIX$KEY_WEATHER_AT", 0L)
        if (at <= 0L || System.currentTimeMillis() - at > WEATHER_FRESH_MS) return ""
        val word = stringPreference(shared, "$FLUTTER_PREFIX$KEY_WEATHER")
        return if (word.isEmpty()) "$temperature°" else "$temperature°  $word"
    }

    /// How much bigger or smaller than a three-by-two cell this plate is.
    ///
    /// Width decides most of it (type follows the line it sits on) and height
    /// tempers it (a wide, one-row plate must not shout). Clamped, because a
    /// launcher can report anything, including zero before the first layout.
    private fun widgetScale(minWidth: Int, minHeight: Int): Float {
        if (minWidth <= 0 || minHeight <= 0) return 1f
        val widthFactor = minWidth / 250f
        val heightFactor = minHeight / 145f
        val factor = kotlin.math.sqrt(widthFactor * heightFactor)
        return factor.coerceIn(0.82f, 1.75f)
    }

    /// Dart writes every `SharedPreferences` integer as a Java **long**
    /// (`putLong`), so `getInt` on one of those keys throws a
    /// `ClassCastException` — which is precisely how the 1.35.1 plate went
    /// blank. These two read whatever is actually stored.
    private fun intPreference(
        shared: android.content.SharedPreferences,
        key: String,
        fallback: Int,
    ): Int = try {
        shared.getInt(key, fallback)
    } catch (_: ClassCastException) {
        try {
            shared.getLong(key, fallback.toLong()).toInt()
        } catch (_: ClassCastException) {
            shared.getString(key, null)?.toIntOrNull() ?: fallback
        }
    }

    /// The same lesson for strings: a key written as something else than a
    /// string still yields a readable line, and a key that is missing yields
    /// nothing at all rather than a throw.
    private fun stringPreference(
        shared: android.content.SharedPreferences,
        key: String,
    ): String = try {
        shared.getString(key, null).orEmpty()
    } catch (_: ClassCastException) {
        shared.all[key]?.toString().orEmpty()
    }

    private fun longPreference(
        shared: android.content.SharedPreferences,
        key: String,
        fallback: Long,
    ): Long = try {
        shared.getLong(key, fallback)
    } catch (_: ClassCastException) {
        try {
            shared.getInt(key, fallback.toInt()).toLong()
        } catch (_: ClassCastException) {
            shared.getString(key, null)?.toLongOrNull() ?: fallback
        }
    }

    private fun quoteTextSizeSp(length: Int, compact: Boolean): Float = when {
        compact && length >= 55 -> 12.5f
        compact && length >= 35 -> 13.5f
        compact -> 15f
        length >= 105 -> 13.5f
        length >= 70 -> 15f
        else -> 17f
    }

    private data class Moment(
        val text: String,
        val reference: String,
        val kind: String = "حدیث",
        /// The row's address in the app: `shiaai://reader?book=…&record_id=…`.
        val link: String? = null,
    )

    companion object {
        private const val ACTION_REFRESH = "com.shiaai.app.ACTION_REFRESH_MOMENT"
        private const val ACTION_TICK = "com.shiaai.app.ACTION_MOMENT_TICK"
        private const val PREFS_NAME = "moment_widget"

        /** Fifteen minutes: how often the plate shows a different hadith. */
        private const val SLOT_MS = 15L * 60L * 1000L
        private const val TICK_REQUEST = 43821

        /** A weather reading older than this is hidden, not shown as current. */
        private const val WEATHER_FRESH_MS = 90L * 60L * 1000L

        /** Arms the next fifteen-minute tick. Android's AppWidget period
         * cannot go below 30 minutes, hence the alarm. */
        fun scheduleNext(context: Context) {
            val alarm = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
            val pending = tickIntent(context)
            val at = System.currentTimeMillis() + SLOT_MS
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    // Fires in Doze too; the platform rate-limits this to about
                    // once every nine minutes, which a fifteen-minute tick
                    // never trips.
                    alarm.setAndAllowWhileIdle(AlarmManager.RTC, at, pending)
                } else {
                    @Suppress("DEPRECATION")
                    alarm.set(AlarmManager.RTC, at, pending)
                }
            } catch (_: SecurityException) {
                // Some vendor ROMs refuse exact alarms; the platform's own
                // half-hourly update keeps the plate alive.
            }
        }

        fun cancelTick(context: Context) {
            val alarm = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
            alarm.cancel(tickIntent(context))
        }

        private fun tickIntent(context: Context): PendingIntent {
            val intent = Intent(context, MomentWidgetProvider::class.java).setAction(ACTION_TICK)
            return PendingIntent.getBroadcast(
                context,
                TICK_REQUEST,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }

        /** Where the Flutter client keeps its own preferences, and the prefix
         * it puts on every key inside them. */
        private const val FLUTTER_PREFS = "FlutterSharedPreferences"
        private const val FLUTTER_PREFIX = "flutter."
        private const val KEY_NEXT_PRAYER = "widget_next_prayer"
        private const val KEY_HIJRI_ADJUST = "widget_hijri_adjust"
        private const val KEY_HIJRI_DAYS = "widget_hijri_days"
        private const val KEY_HIJRI_START = "widget_hijri_start"
        private const val KEY_LOCATION = "widget_location"
        private const val KEY_TEMPERATURE = "widget_temperature"
        private const val KEY_WEATHER = "widget_weather"
        private const val KEY_WEATHER_AT = "widget_weather_at"
        private const val KEY_MOMENTS = "widget_moments"
        private const val KEY_DB_DIR = "widget_db_dir"

        /** Asked by the app after it has written a fresh batch of lines. */
        fun refreshAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, MomentWidgetProvider::class.java))
            val provider = MomentWidgetProvider()
            ids.forEach { id ->
                // updateOne already falls back to a minimal plate, but a throw
                // from inside that fallback must not cost the other widgets —
                // or the tick that re-arms this one — their turn.
                try {
                    provider.updateOne(context, manager, id, stable = false)
                } catch (_: Throwable) {
                }
            }
        }

        /** Hadith first (Ghurar al-Hikam, then Waseelat al-Hikmah). The app's
         * cache fills any gap (a database the widget could not open). Built-in
         * narrations are last. A Quran verse is never used here. */
        private fun loadMoments(context: Context, compact: Boolean): List<Moment> {
            // A compact plate receives shorter narrations; the full widget can
            // show longer hadith with a proportionally smaller font.
            val maxCharacters = if (compact) 70 else 140
            val live = ArrayList<Moment>(24)
            live += queryHadith(databaseFile(context, "hakam.db"), "hakam", "غرر الحکم", maxCharacters)
            live += queryHadith(databaseFile(context, "hidaya.db"), "hidaya", "وسیلۃ الحکم", maxCharacters)
            if (live.isNotEmpty()) return live
            val cached = loadCached(context)
                .filter { it.kind != "آیت" && it.text.length <= maxCharacters }
            if (cached.isNotEmpty()) return cached
            return fallbackMoments.filter { it.text.length <= maxCharacters }.ifEmpty { fallbackMoments }
        }

        private fun databaseFile(context: Context, name: String): File? {
            val prefs = context.getSharedPreferences(FLUTTER_PREFS, Context.MODE_PRIVATE)
            val hinted = prefs.getString("$FLUTTER_PREFIX$KEY_DB_DIR", null)
            val databases = context.getDatabasePath("shia_library").parentFile
            val candidates = listOfNotNull(
                hinted?.let { File(it, name) },
                databases?.let { File(File(it, "shia_library"), name) },
                File(File(context.applicationInfo.dataDir, "databases/shia_library"), name),
                File(File(context.applicationInfo.dataDir, "app_flutter/shia_library"), name),
            )
            return candidates.firstOrNull { it.isFile && it.length() > 1024L }
        }

        /// The address the app opens for one narration. The record id is the
        /// same `Parags` key the Dart side resolves, so the reader lands on the
        /// exact line; the section id puts the right chapter behind it.
        private fun linkFor(book: String, recordId: Long, sectionId: Long): String? {
            if (recordId <= 0) return null
            val path = "book=$book&record_id=$recordId" + if (sectionId > 0) "&section_id=$sectionId" else ""
            return "shiaai://reader?$path"
        }

        private fun queryHadith(
            file: File?,
            book: String,
            label: String,
            maxCharacters: Int,
        ): List<Moment> {
            if (file == null) return emptyList()
            val sql = """
                SELECT COALESCE(NULLIF(p.ID, ''), -p.rowid) AS record_id,
                       COALESCE(p.Secid, 0) AS section_id,
                       p.mean, p.txt, COALESCE(s.title, '')
                FROM Parags AS p
                LEFT JOIN Sections AS s ON s.Secid = p.Secid
                WHERE LENGTH(COALESCE(p.mean, '')) BETWEEN 12 AND $maxCharacters
                  AND LENGTH(COALESCE(p.txt, '')) BETWEEN 6 AND ${maxCharacters + 20}
                ORDER BY RANDOM() LIMIT 12
            """.trimIndent()
            return query(file, sql) { cursor ->
                val recordId = cursor.getLong(0)
                val sectionId = cursor.getLong(1)
                val urdu = cursor.getString(2)?.trim().orEmpty()
                val arabic = cursor.getString(3)?.trim().orEmpty()
                val section = cursor.getString(4)?.trim().orEmpty()
                // The Urdu line is the translation the reader wants to read;
                // the Arabic matn is the fallback when a book carries no
                // translation for that narration.
                val text = urdu.ifBlank { arabic }
                if (text.length < 8) null
                else Moment(
                    text,
                    if (section.isBlank()) label else "$label — $section",
                    link = linkFor(book, recordId, sectionId),
                )
            }
        }

        private fun query(
            file: File,
            sql: String,
            map: (android.database.Cursor) -> Moment?,
        ): List<Moment> {
            var database: SQLiteDatabase? = null
            var cursor: android.database.Cursor? = null
            return try {
                database = SQLiteDatabase.openDatabase(
                    file.absolutePath,
                    null,
                    SQLiteDatabase.OPEN_READONLY,
                )
                cursor = database.rawQuery(sql, null)
                val found = ArrayList<Moment>(12)
                while (cursor.moveToNext()) {
                    val moment = map(cursor) ?: continue
                    found += moment
                }
                found
            } catch (_: Exception) {
                emptyList()
            } finally {
                cursor?.close()
                database?.close()
            }
        }

        private fun loadCached(context: Context): List<Moment> {
            val prefs = context.getSharedPreferences(FLUTTER_PREFS, Context.MODE_PRIVATE)
            val raw = prefs.getString("$FLUTTER_PREFIX$KEY_MOMENTS", null) ?: return emptyList()
            return try {
                val array = JSONArray(raw)
                buildList {
                    for (index in 0 until array.length()) {
                        val item = array.optJSONObject(index) ?: continue
                        val text = item.optString("text").trim()
                        val reference = item.optString("reference").trim()
                        if (text.isEmpty()) continue
                        val link = linkFor(
                            item.optString("book"),
                            item.optLong("record_id", 0L),
                            item.optLong("section_id", 0L),
                        )
                        add(Moment(text, reference, item.optString("kind").ifBlank { "حدیث" }, link))
                    }
                }
            } catch (_: Exception) {
                emptyList()
            }
        }

        // Shown only while no hadith book has been downloaded. Once hakam.db or
        // hidaya.db is on the device the plate uses those, not these lines.
        private val fallbackMoments = listOf(
            Moment("لوگوں میں سب سے بہتر وہ ہے جو لوگوں کو سب سے زیادہ نفع پہنچائے۔", "حدیثِ نبوی ﷺ"),
            Moment("ہر شخص کی قدر اتنی ہے جتنا وہ اچھی طرح کرتا ہے۔", "نہج البلاغہ — حکمت"),
            Moment("علم ایک باعزت وراثت ہے۔", "غرر الحکم"),
            Moment("بہترین عبادت وہ ہے جو چھپ کر کی جائے۔", "الکافی"),
            Moment("جو اپنے نفس کا محاسبہ کرتا ہے وہ نفع میں رہتا ہے، اور جو غافل رہتا ہے وہ نقصان میں۔", "غرر الحکم"),
            Moment("علم مال سے بہتر ہے، کیونکہ علم تیری حفاظت کرتا ہے اور مال کی حفاظت تجھے کرنی پڑتی ہے۔", "غرر الحکم"),
            Moment("دل کی درستی سے جسم کی درستی ہے، اور دل کی خرابی سے جسم کی خرابی۔", "بحار الانوار"),
            Moment("جو اللہ کے لیے خاموش رہا، اس کا دل روشن ہوا۔", "غرر الحکم"),
        )

    }
}
