package com.honghoa.blur_pic_censor

import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.os.Handler
import android.os.Looper
import android.util.Log
import androidx.exifinterface.media.ExifInterface
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.nio.ByteBuffer
import java.util.concurrent.Executors

/** Cùng giao thức với ios/Runner/AppDelegate.swift. Phía Dart: lib/services/vision.dart. */
class MainActivity : FlutterActivity() {
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private val frames = Executors.newSingleThreadExecutor()
    private var writer: FrameWriter? = null
    private var video: VideoChannel? = null
    private var camera: CameraChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        video = VideoChannel(applicationContext, messenger)
        camera = CameraChannel(this, messenger)
        // Video ghép từ từng khung hình (ảnh động).
        MethodChannel(messenger, "blur_pic_censor/frames").setMethodCallHandler { call, result ->
            frames.execute {
                try {
                    when (call.method) {
                        "start" -> {
                            writer?.abort()
                            writer = FrameWriter(call.argument("path")!!, call.argument("width")!!,
                                call.argument("height")!!, call.argument("fps")!!)
                        }
                        "add" -> writer!!.add(call.arguments as ByteArray)
                        "finish" -> { writer!!.finish(call.argument("loops")!!); writer = null }
                        "abort" -> { writer?.abort(); writer = null }
                        else -> throw IllegalArgumentException(call.method)
                    }
                    main.post { result.success(null) }
                } catch (e: Throwable) {
                    Log.e("FrameWriter", call.method, e)
                    writer?.abort()
                    writer = null
                    main.post { result.error("frames", e.message, null) }
                }
            }
        }
        MethodChannel(messenger, "blur_pic_censor/vision").setMethodCallHandler { call, result ->
            worker.execute {
                try {
                    val out = handle(call)
                    main.post { result.success(out) }
                } catch (e: Throwable) {
                    main.post { result.error("vision", e.message, null) }
                }
            }
        }
    }

    override fun onRequestPermissionsResult(code: Int, permissions: Array<out String>, results: IntArray) {
        super.onRequestPermissionsResult(code, permissions, results)
        if (code == CameraChannel.PERMISSION || code == CameraChannel.MICROPHONE) camera?.onPermission(results.firstOrNull() == PackageManager.PERMISSION_GRANTED)
    }

    override fun onDestroy() {
        video?.cancel()
        camera?.close()
        super.onDestroy()
    }

    private fun handle(call: MethodCall): Any? {
        if (call.method == "metadata") return metadata(call.argument<String>("path")!!)
        val width = call.argument<Int>("width")!!
        val height = call.argument<Int>("height")!!
        val bmp = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        try {
            bmp.copyPixelsFromBuffer(ByteBuffer.wrap(call.argument<ByteArray>("bytes")!!))
            return when (call.method) {
                "detect" -> Detector.detect(bmp, call.argument<List<String>>("kinds")!!.toSet())
                "meshes" -> Detector.meshes(bmp)
                "subjectMask" -> Detector.subjectMask(bmp)
                "encodeJpeg" -> {
                    val quality = ((call.argument<Double>("quality") ?: 0.92) * 100).toInt()
                    File(call.argument<String>("path")!!).outputStream().use {
                        bmp.compress(Bitmap.CompressFormat.JPEG, quality, it)
                    }
                }
                else -> throw IllegalArgumentException(call.method)
            }
        } finally {
            bmp.recycle()
        }
    }

    private fun metadata(path: String): Map<String, Any?> {
        val exif = ExifInterface(path)
        val at = exif.latLong
        val camera = listOfNotNull(
            exif.getAttribute(ExifInterface.TAG_MAKE), exif.getAttribute(ExifInterface.TAG_MODEL))
        return mapOf(
            "latitude" to at?.get(0),
            "longitude" to at?.get(1),
            "date" to (exif.getAttribute(ExifInterface.TAG_DATETIME_ORIGINAL)
                ?: exif.getAttribute(ExifInterface.TAG_DATETIME)),
            "camera" to camera.joinToString(" ").ifBlank { null })
    }
}
