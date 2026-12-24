package com.honghoa.tidysafe

import android.content.Intent
import android.os.Build
import android.view.View
import android.view.ViewGroup
import androidx.annotation.RequiresApi
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

// FlutterFragmentActivity là bắt buộc để local_auth (vân tay) hoạt động.
class MainActivity : FlutterFragmentActivity() {
    private var device: DeviceChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        device = DeviceChannel(this, flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun onRequestPermissionsResult(code: Int, names: Array<String>, results: IntArray) {
        if (device?.asker?.onPermissions(code) == true) return
        super.onRequestPermissionsResult(code, names, results)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(code: Int, result: Int, data: Intent?) {
        if (device?.asker?.onResult(code, result, data) == true) return
        @Suppress("DEPRECATION")
        super.onActivityResult(code, result, data)
    }

    override fun onStop() {
        device?.video?.closePlayer()
        super.onStop()
    }

    override fun onDestroy() {
        device?.close()
        device = null
        super.onDestroy()
    }

    // Gõ bàn phím cứng (hay dùng BlueStacks) thì Android phủ một lớp xám lên view đang được chọn,
    // mà ở đây view đó là cả màn hình Flutter.
    override fun onPostResume() {
        super.onPostResume()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) noHighlight(window.decorView)
    }

    @RequiresApi(Build.VERSION_CODES.O)
    private fun noHighlight(v: View) {
        v.defaultFocusHighlightEnabled = false
        if (v is ViewGroup) for (i in 0 until v.childCount) noHighlight(v.getChildAt(i))
    }
}
