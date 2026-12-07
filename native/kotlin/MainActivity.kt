package com.avi.torah_daily

import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "torah_daily/native")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "saveData" -> {
                        val json = call.argument<String>("json") ?: ""
                        Store.save(this, json)
                        ShabbatWidget.refreshAll(this)
                        Lock.schedule(applicationContext)
                        Lock.maybeRun(applicationContext, false)
                        result.success(true)
                    }
                    "setWallpaperNow" -> {
                        val ctx = applicationContext
                        Thread {
                            val ok = try { Lock.applyWallpaper(ctx) } catch (e: Exception) { false }
                            runOnUiThread { result.success(ok) }
                        }.start()
                    }
                    "requestNotifications" -> {
                        if (Build.VERSION.SDK_INT >= 33) {
                            requestPermissions(arrayOf("android.permission.POST_NOTIFICATIONS"), 7)
                        }
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
