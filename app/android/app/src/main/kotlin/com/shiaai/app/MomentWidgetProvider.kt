package com.shiaai.app

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.database.sqlite.SQLiteDatabase
import android.os.Build
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import java.io.File
import kotlin.random.Random

/** **حدیثِ وقت** on the launcher: one hadith, with its source, changed by
 * itself every fifteen minutes.
 *
 * The plate is cut for the cell the launcher gives it: a compact cell keeps a
 * shorter narration, its source, and the refresh button; a taller cell also
 * shows the next prayer and the Hijri date. Resizing triggers a fresh layout
 * selection, and both layouts carry the same view ids.
 *
 * The narration is read from the hadith books on the phone (Ghurar al-Hikam,
 * Waseelat al-Hikmah, and the cache the app writes after it has opened them).
 * Quran verses are deliberately never used here: this plate is a hadith.
 * Built-in narrations are only the last resort, for a phone that has not
 * downloaded a hadith book yet.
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
        // The launcher tells the widget how much room it has. A cell shorter
        // than a full row of text gets the compact plate.
        val options = manager.getAppWidgetOptions(id)
        val minHeight = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0)
        val minWidth = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
        val compact = (minHeight in 1 until 160) || (minWidth in 1 until 210)
        val views = RemoteViews(
            context.packageName,
            if (compact) R.layout.moment_widget_small else R.layout.moment_widget,
        )
        val moments = loadMoments(context, compact)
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
            quoteTextSizeSp(quote.text.length, compact),
        )

        // The next prayer and the Hijri date, as the app itself calculates
        // them. The widget reads them from the app's own preferences, so the
        // plate on the home screen never disagrees with the card in the app.
        val shared = context.getSharedPreferences(FLUTTER_PREFS, Context.MODE_PRIVATE)
        val nextPrayer = shared.getString("$FLUTTER_PREFIX$KEY_NEXT_PRAYER", null)
        val hijri = shared.getString("$FLUTTER_PREFIX$KEY_HIJRI", null)
        views.setTextViewText(R.id.moment_next_prayer, nextPrayer ?: "")
        views.setTextViewText(R.id.moment_hijri, hijri ?: "")
        views.setViewVisibility(
            R.id.moment_next_prayer,
            if (compact || nextPrayer.isNullOrEmpty()) View.GONE else View.VISIBLE,
        )
        views.setViewVisibility(
            R.id.moment_hijri,
            if (compact || hijri.isNullOrEmpty()) View.GONE else View.VISIBLE,
        )

        val refreshIntent = Intent(context, MomentWidgetProvider::class.java).apply { action = ACTION_REFRESH }
        views.setOnClickPendingIntent(
            R.id.moment_refresh,
            PendingIntent.getBroadcast(context, id, refreshIntent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        )
        val openIntent = Intent(context, MainActivity::class.java)
        views.setOnClickPendingIntent(
            R.id.moment_root,
            PendingIntent.getActivity(context, id + 1000, openIntent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        )
        manager.updateAppWidget(id, views)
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
    )

    companion object {
        private const val ACTION_REFRESH = "com.shiaai.app.ACTION_REFRESH_MOMENT"
        private const val ACTION_TICK = "com.shiaai.app.ACTION_MOMENT_TICK"
        private const val PREFS_NAME = "moment_widget"

        /** Fifteen minutes: how often the plate shows a different hadith. */
        private const val SLOT_MS = 15L * 60L * 1000L
        private const val TICK_REQUEST = 43821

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
        private const val KEY_HIJRI = "widget_hijri"
        private const val KEY_MOMENTS = "widget_moments"
        private const val KEY_DB_DIR = "widget_db_dir"

        /** Asked by the app after it has written a fresh batch of lines. */
        fun refreshAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, MomentWidgetProvider::class.java))
            val provider = MomentWidgetProvider()
            ids.forEach { provider.updateOne(context, manager, it, stable = false) }
        }

        /** Hadith first (Ghurar al-Hikam, then Waseelat al-Hikmah). The app's
         * cache fills any gap (a database the widget could not open). Built-in
         * narrations are last. A Quran verse is never used here. */
        private fun loadMoments(context: Context, compact: Boolean): List<Moment> {
            // A compact plate receives shorter narrations; the full widget can
            // show longer hadith with a proportionally smaller font.
            val maxCharacters = if (compact) 70 else 140
            val live = ArrayList<Moment>(24)
            live += queryHadith(databaseFile(context, "hakam.db"), "غرر الحکم", maxCharacters)
            live += queryHadith(databaseFile(context, "hidaya.db"), "وسیلۃ الحکم", maxCharacters)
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

        private fun queryHadith(file: File?, label: String, maxCharacters: Int): List<Moment> {
            if (file == null) return emptyList()
            val sql = """
                SELECT p.mean, p.txt, COALESCE(s.title, '')
                FROM Parags AS p
                LEFT JOIN Sections AS s ON s.Secid = p.Secid
                WHERE LENGTH(COALESCE(p.mean, '')) BETWEEN 12 AND $maxCharacters
                  AND LENGTH(COALESCE(p.txt, '')) BETWEEN 6 AND ${maxCharacters + 20}
                ORDER BY RANDOM() LIMIT 10
            """.trimIndent()
            return query(file, sql) { cursor ->
                val urdu = cursor.getString(0)?.trim().orEmpty()
                val arabic = cursor.getString(1)?.trim().orEmpty()
                val section = cursor.getString(2)?.trim().orEmpty()
                // The Urdu line is the translation the reader wants to read;
                // the Arabic matn is the fallback when a book carries no
                // translation for that narration.
                val text = urdu.ifBlank { arabic }
                if (text.length < 8) null
                else Moment(text, if (section.isBlank()) label else "$label — $section")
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
                        add(Moment(text, reference, item.optString("kind").ifBlank { "حدیث" }))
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
