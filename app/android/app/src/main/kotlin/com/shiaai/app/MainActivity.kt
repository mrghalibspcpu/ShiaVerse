package com.shiaai.app

import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.shiaai.app/update")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "version" -> result.success(AppUpdate.currentVersion(this))
                    "start" -> try {
                        AppUpdate.start(this, call.argument<String>("version")!!,
                            call.argument<String>("url")!!, call.argument<String>("sha256")!!,
                            (call.argument<Number>("size")!!).toLong())
                        result.success(null)
                    } catch (e: Exception) { result.error("download", e.message, null) }
                    "status", "install" -> Thread {
                        try {
                            val status = AppUpdate.status(this)
                            Handler(Looper.getMainLooper()).post {
                                try {
                                    result.success(if (call.method == "install" && status == "ready") AppUpdate.install(this) else status)
                                } catch (e: Exception) { result.error("install", e.message, null) }
                            }
                        } catch (e: Exception) {
                            Handler(Looper.getMainLooper()).post { result.error("status", e.message, null) }
                        }
                    }.start()
                    else -> result.notImplemented()
                }
            }
        // Flutter, the Quran WebView and RemoteViews all read the very same
        // unmodified font resource; it must not also be packed as a Flutter asset.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.shiaai.app/font")
            .setMethodCallHandler { call, result ->
                if (call.method != "readHashmi") {
                    result.notImplemented()
                } else {
                    Thread {
                        try {
                            val bytes = resources.openRawResource(R.font.hashmi_nastaleeq).use { it.readBytes() }
                            Handler(Looper.getMainLooper()).post { result.success(bytes) }
                        } catch (e: Exception) {
                            Handler(Looper.getMainLooper()).post { result.error("font", e.message, null) }
                        }
                    }.start()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.shiaai.app/widget")
            .setMethodCallHandler { call, result ->
                if (call.method == "refresh") {
                    MomentWidgetProvider.refreshAll(this)
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }
}
