package com.shiaai.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

/**
 * Play Store edition stub for the self-updater.
 *
 * Google Play delivers updates for this build, so there is deliberately no
 * downloader, no install intent and no download-complete receiver here: the
 * real implementation lives only in the `apkpure` flavor source set
 * (src/apkpure) and is not compiled into the Play bundle at all. The two
 * read-only helpers stay because shared code (MainActivity's channel and
 * the Settings "installed version" row) still asks for the version.
 */
object AppUpdate {
    fun currentVersion(context: Context): String =
        context.packageManager.getPackageInfo(context.packageName, 0).versionName ?: "0.0.0"

    /** `1.36.0 (10063)` — read from the installed package, never a constant. */
    fun versionInfo(context: Context): String {
        val info = context.packageManager.getPackageInfo(context.packageName, 0)
        val name = info.versionName ?: "0.0.0"
        val code = if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else @Suppress("DEPRECATION") info.versionCode.toLong()
        return "$name ($code)"
    }

    /** No-op: the Play edition never downloads an APK. */
    fun start(context: Context, version: String, url: String, sha256: String, size: Long) {
    }

    /** Nothing is ever downloading in this edition. */
    fun status(context: Context): String = "none"

    /** Nothing to install: Play owns updates here. */
    fun install(context: Context): String = "unsupported"

    fun matchesDownload(context: Context, id: Long): Boolean = false
}

class AppUpdateReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        // Intentionally empty: this edition registers no downloads, and the
        // Play manifest removes this receiver entirely.
    }
}
