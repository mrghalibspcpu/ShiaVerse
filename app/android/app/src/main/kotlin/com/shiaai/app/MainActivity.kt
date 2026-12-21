package com.shiaai.app

import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // 1.35: no screenshot lock. Readers do photograph a page to send to
        // someone, and on some phones the lock also blacked out the recitation
        // page in split screen. What stays is what cannot be taken away from a
        // reader: the WebView below is not debuggable, the build is obfuscated,
        // and the library is copied by its own share button, deliberately.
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

        // The share sheet for a poster drawn in Flutter, the gallery the reader
        // can fall back on, and plain text.
        //
        // Every answer is a short status string ("ok", or why not) rather than a
        // bare boolean: a poster that could not be handed over used to fall
        // through to a text-only share without a word, which is the bug readers
        // reported as "the picture never arrives on WhatsApp".
        MethodChannel(messenger, "com.shiaai.app/share")
            .setMethodCallHandler { call, result ->
                val text = call.argument<String>("text").orEmpty()
                when (call.method) {
                    "image", "save" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        if (bytes == null || bytes.isEmpty()) {
                            result.success(ShareCenter.NOT_AN_IMAGE)
                            return@setMethodCallHandler
                        }
                        main.post {
                            try {
                                val status = if (call.method == "save") {
                                    ShareCenter.saveToGallery(this, bytes)
                                } else {
                                    ShareCenter.shareImage(this, bytes, text)
                                }
                                result.success(status)
                            } catch (e: Exception) {
                                result.success("error: ${e.message}")
                            }
                        }
                    }
                    "text" -> main.post {
                        try {
                            result.success(ShareCenter.shareText(this, text))
                        } catch (e: Exception) {
                            result.success("error: ${e.message}")
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
