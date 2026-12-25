package com.honghoa.sunnyreel

import android.content.pm.ActivityInfo
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val film = Film(applicationContext)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "sunnyreel/film").setMethodCallHandler { call, result ->
            if (call.method == "hold") {
                // Đang quay phim thì khóa chiều màn hình hiện tại.
                requestedOrientation = if (call.argument<Boolean>("on") == true) ActivityInfo.SCREEN_ORIENTATION_LOCKED else ActivityInfo.SCREEN_ORIENTATION_SENSOR
                result.success(null)
            } else {
                film.handle(call, result)
            }
        }
    }
}
