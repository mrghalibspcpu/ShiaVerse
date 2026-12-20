package com.shiaai.app

import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // The library is text and artwork the app itself owns: its screens
        // must not be copied out by a screenshot, a screen recorder or the
        // recent-apps thumbnail. FLAG_SECURE blanks all three. The share
        // button draws a poster on purpose, so sharing still works.
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        // A WebView (the recitation page) must never be inspectable over USB.
        try {
            android.webkit.WebView.setWebContentsDebuggingEnabled(false)
        } catch (_: Throwable) {
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        val main = Handler(Looper.getMainLooper())

        MethodChannel(messenger, "com.shiaai.app/update")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "version" -> result.success(AppUpdate.currentVersion(this))
                    "versionInfo" -> result.success(AppUpdate.versionInfo(this))
                    // The ABI list is what makes the update a ~30 MB download
                    // instead of the 76 MB universal APK on every phone.
                    "abis" -> result.success(Build.SUPPORTED_ABIS.toList())
                    "start" -> try {
                        AppUpdate.start(this, call.argument<String>("version")!!,
                            call.argument<String>("url")!!, call.argument<String>("sha256")!!,
                            (call.argument<Number>("size")!!).toLong())
                        result.success(null)
                    } catch (e: Exception) { result.error("download", e.message, null) }
                    "status", "install" -> Thread {
                        try {
                            val status = AppUpdate.status(this)
                            main.post {
                                try {
                                    result.success(if (call.method == "install" && status == "ready") AppUpdate.install(this) else status)
                                } catch (e: Exception) { result.error("install", e.message, null) }
                            }
                        } catch (e: Exception) {
                            main.post { result.error("status", e.message, null) }
                        }
                    }.start()
                    else -> result.notImplemented()
                }
            }

        // Flutter, the Quran WebView and RemoteViews all read the very same
        // unmodified font resource; it must not also be packed as a Flutter asset.
        MethodChannel(messenger, "com.shiaai.app/font")
            .setMethodCallHandler { call, result ->
                if (call.method != "readHashmi") {
                    result.notImplemented()
                } else {
                    Thread {
                        try {
                            val bytes = resources.openRawResource(R.font.hashmi_nastaleeq).use { it.readBytes() }
                            main.post { result.success(bytes) }
                        } catch (e: Exception) {
                            main.post { result.error("font", e.message, null) }
                        }
                    }.start()
                }
            }

        MethodChannel(messenger, "com.shiaai.app/widget")
            .setMethodCallHandler { call, result ->
                if (call.method == "refresh") {
                    MomentWidgetProvider.refreshAll(this)
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }

        // The share sheet for a poster drawn in Flutter, and for plain text.
        MethodChannel(messenger, "com.shiaai.app/share")
            .setMethodCallHandler { call, result ->
                val text = call.argument<String>("text").orEmpty()
                when (call.method) {
                    "image" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        if (bytes == null || bytes.isEmpty()) {
                            result.error("image", "empty poster", null)
                            return@setMethodCallHandler
                        }
                        main.post {
                            try {
                                result.success(ShareCenter.shareImage(this, bytes, text))
                            } catch (e: Exception) {
                                result.error("image", e.message, null)
                            }
                        }
                    }
                    "text" -> main.post {
                        try {
                            result.success(ShareCenter.shareText(this, text))
                        } catch (e: Exception) {
                            result.error("text", e.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
