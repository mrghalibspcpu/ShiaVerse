package com.shiaai.app

import android.app.DownloadManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.Settings
import androidx.core.app.NotificationCompat
import androidx.core.content.FileProvider
import java.io.File
import java.security.MessageDigest

/** Updates are downloaded by the OS, not by a short-lived Flutter isolate. */
object AppUpdate {
    private const val PREFS = "shiaverse_update"
    private const val CHANNEL = "shiaverse_update_ready"
    private const val NOTIFICATION = 13202
    private val versionPattern = Regex("^[0-9]+\\.[0-9]+\\.[0-9]+$")
    private val hashPattern = Regex("^[0-9a-f]{64}$")

    /** The release files this app will fetch: the universal APK and the three
     * per-CPU splits, all published under `app-v<version>`. Nothing else is
     * accepted, so a tampered preference cannot point the downloader at some
     * other host or file. */
    private val urlPattern = Regex(
        "^https://github\\.com/mrghalibspcpu/ShiaVerse/releases/download/app-v" +
            "([0-9]+\\.[0-9]+\\.[0-9]+)/ShiaVerse-\\1(-arm64-v8a|-armeabi-v7a|-x86_64)?\\.apk$"
    )
    private fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
    private fun file(context: Context): File = File(
        requireNotNull(context.getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS)),
        "shiaverse-update.apk"
    )
    private fun manager(context: Context) = context.getSystemService(Context.DOWNLOAD_SERVICE) as DownloadManager

    fun currentVersion(context: Context): String =
        context.packageManager.getPackageInfo(context.packageName, 0).versionName ?: "0.0.0"

    /** `1.34.0 (10058)` — read from the installed package, never a constant,
     * so the About card can never show a version the phone is not running. */
    fun versionInfo(context: Context): String {
        val info = context.packageManager.getPackageInfo(context.packageName, 0)
        val name = info.versionName ?: "0.0.0"
        val code = if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else @Suppress("DEPRECATION") info.versionCode.toLong()
        return "$name ($code)"
    }

    fun start(context: Context, version: String, url: String, sha256: String, size: Long) {
        require(versionPattern.matches(version) && hashPattern.matches(sha256))
        require(size in 1..300_000_000L)
        val match = urlPattern.matchEntire(url)
        require(match != null && match.groupValues[1] == version)
        val store = prefs(context)
        val previous = store.getLong("id", -1)
        if (previous >= 0) manager(context).remove(previous)
        val target = file(context)
        if (target.exists()) check(target.delete())
        val request = DownloadManager.Request(Uri.parse(url))
            .setTitle("ShiaVerse $version")
            .setDescription("اپ ڈیٹ ڈاؤن لوڈ ہو رہی ہے")
            .setMimeType("application/vnd.android.package-archive")
            .setNotificationVisibility(DownloadManager.Request.VISIBILITY_VISIBLE)
            // Mobile data is allowed (an update is a deliberate tap) but
            // roaming is not, and the file is written straight into the app's
            // own folder, so no extra storage permission is involved.
            .setAllowedOverMetered(true)
            .setAllowedOverRoaming(false)
            .setRequiresCharging(false)
            .setVisibleInDownloadsUi(false)
            .setDestinationUri(Uri.fromFile(target))
        // Persist expected identity before enqueue; download id is published last.
        store.edit().clear().putString("version", version).putString("sha256", sha256)
            .putLong("size", size).commit()
        val id = manager(context).enqueue(request)
        store.edit().putLong("id", id).commit()
    }

    /** May hash an APK: always call from a worker thread. */
    fun status(context: Context): String {
        val store = prefs(context)
        val id = store.getLong("id", -1)
        if (id < 0) return "none"
        val cursor = manager(context).query(DownloadManager.Query().setFilterById(id)) ?: return "failed"
        cursor.use {
            if (!it.moveToFirst()) return "failed"
            return when (it.getInt(it.getColumnIndexOrThrow(DownloadManager.COLUMN_STATUS))) {
                DownloadManager.STATUS_PENDING, DownloadManager.STATUS_RUNNING,
                DownloadManager.STATUS_PAUSED -> "downloading"
                DownloadManager.STATUS_SUCCESSFUL -> if (validApk(context)) "ready" else "failed"
                else -> "failed"
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun signatures(pm: PackageManager, path: String?, packageName: String): Set<String> {
        val flags = if (Build.VERSION.SDK_INT >= 28) PackageManager.GET_SIGNING_CERTIFICATES else PackageManager.GET_SIGNATURES
        val info = if (path == null) pm.getPackageInfo(packageName, flags) else pm.getPackageArchiveInfo(path, flags)
        if (info == null || info.packageName != packageName) return emptySet()
        val signatures = if (Build.VERSION.SDK_INT >= 28) info.signingInfo?.apkContentsSigners else info.signatures
        return signatures?.map { signature ->
            MessageDigest.getInstance("SHA-256").digest(signature.toByteArray()).joinToString("") { "%02x".format(it) }
        }?.toSet() ?: emptySet()
    }

    @Suppress("DEPRECATION")
    private fun validApk(context: Context): Boolean {
      return try {
        val target = file(context)
        val store = prefs(context)
        val expected = store.getString("sha256", null) ?: return false
        if (!target.isFile || target.length() != store.getLong("size", -1)) return false
        val digest = MessageDigest.getInstance("SHA-256")
        target.inputStream().use { input ->
            val buffer = ByteArray(65536)
            while (true) {
                val count = input.read(buffer)
                if (count < 0) break
                digest.update(buffer, 0, count)
            }
        }
        if (digest.digest().joinToString("") { "%02x".format(it) } != expected) return false
        val pm = context.packageManager
        val archive = pm.getPackageArchiveInfo(target.absolutePath, 0) ?: return false
        if (archive.packageName != context.packageName) return false
        val current = pm.getPackageInfo(context.packageName, 0)
        val nextCode = if (Build.VERSION.SDK_INT >= 28) archive.longVersionCode else archive.versionCode.toLong()
        val currentCode = if (Build.VERSION.SDK_INT >= 28) current.longVersionCode else current.versionCode.toLong()
        val installed = signatures(pm, null, context.packageName)
        nextCode > currentCode && installed.isNotEmpty() && installed == signatures(pm, target.absolutePath, context.packageName)
      } catch (_: Exception) { false }
    }

    /** Android must ask the user to approve an APK install; no silent install. */
    fun install(context: Context): String {
        if (Build.VERSION.SDK_INT >= 26 && !context.packageManager.canRequestPackageInstalls()) {
            context.startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                Uri.parse("package:${context.packageName}")))
            return "permission"
        }
        val uri = FileProvider.getUriForFile(context, "${context.packageName}.updates", file(context))
        context.startActivity(Intent(Intent.ACTION_VIEW).setDataAndType(uri, "application/vnd.android.package-archive")
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION))
        return "installer"
    }

    fun notifyReady(context: Context) {
        val notificationManager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= 26) {
            notificationManager.createNotificationChannel(NotificationChannel(CHANNEL, "ShiaVerse updates", NotificationManager.IMPORTANCE_DEFAULT))
        }
        val intent = Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        val pending = PendingIntent.getActivity(context, 0, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val notification = NotificationCompat.Builder(context, CHANNEL)
            .setSmallIcon(context.applicationInfo.icon)
            .setContentTitle("ShiaVerse اپ ڈیٹ تیار ہے")
            .setContentText("انسٹال کرنے کے لیے کھولیں")
            .setAutoCancel(true).setContentIntent(pending).build()
        try { notificationManager.notify(NOTIFICATION, notification) } catch (_: SecurityException) { }
    }

    fun matchesDownload(context: Context, id: Long): Boolean = id >= 0 && prefs(context).getLong("id", -1) == id
}

class AppUpdateReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != DownloadManager.ACTION_DOWNLOAD_COMPLETE) return
        if (!AppUpdate.matchesDownload(context, intent.getLongExtra(DownloadManager.EXTRA_DOWNLOAD_ID, -1))) return
        val pending = goAsync()
        Thread {
            try { if (AppUpdate.status(context) == "ready") AppUpdate.notifyReady(context) }
            finally { pending.finish() }
        }.start()
    }
}
