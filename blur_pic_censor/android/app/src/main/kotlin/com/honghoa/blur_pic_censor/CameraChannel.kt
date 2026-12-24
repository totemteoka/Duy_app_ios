package com.honghoa.blur_pic_censor

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Matrix
import android.net.Uri
import android.provider.Settings
import android.util.Log
import android.util.Size
import android.view.Surface
import androidx.camera.core.Camera
import androidx.camera.core.CameraSelector
import androidx.camera.core.FocusMeteringAction
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageCapture
import androidx.camera.core.ImageCaptureException
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
import androidx.camera.core.SurfaceOrientedMeteringPointFactory
import androidx.camera.core.resolutionselector.AspectRatioStrategy
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.core.resolutionselector.ResolutionStrategy
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.nio.ByteBuffer
import java.util.concurrent.Executors

/**
 * Camera trong app. Phía Dart (lib/camera/camera_feed.dart) xin từng khung hình khi vẽ xong khung trước,
 * nên máy yếu chỉ chậm đi chứ không dồn khung.
 */
class CameraChannel(private val activity: FlutterActivity, messenger: BinaryMessenger) {
    companion object {
        const val PERMISSION = 7301
        const val MICROPHONE = 7302
    }

    private val worker = Executors.newSingleThreadExecutor()
    private val main = ContextCompat.getMainExecutor(activity)
    private var provider: ProcessCameraProvider? = null
    private var camera: Camera? = null
    private var capture: ImageCapture? = null
    private var front = true
    private var recorder: Recorder? = null
    private var stream: Preview? = null

    /** Đang chờ camera đưa luồng quay; gọi để báo thất bại. */
    private var starting: (() -> Unit)? = null
    private var asking: Pair<MethodCall, MethodChannel.Result>? = null

    /** Lượt xin khung hình đang chờ; true nếu cần cả lưới mặt. */
    @Volatile private var waiting: Pair<MethodChannel.Result, Boolean>? = null

    init {
        MethodChannel(messenger, "blur_pic_censor/camera").setMethodCallHandler { call, result ->
            try {
                handle(call, result)
            } catch (e: Throwable) {
                Log.e("Camera", call.method, e)
                result.error("camera", e.message, null)
            }
        }
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "open" -> {
                if (ContextCompat.checkSelfPermission(activity, Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED) {
                    open(call, result)
                } else {
                    asking?.second?.error("denied", null, null)
                    asking = call to result
                    ActivityCompat.requestPermissions(activity, arrayOf(Manifest.permission.CAMERA), PERMISSION)
                }
            }
            "next" -> {
                waiting?.first?.success(null)
                waiting = if (camera == null) { result.success(null); null } else result to (call.argument<Boolean>("faces") ?: false)
            }
            "shoot" -> shoot(call.argument("path")!!, call.argument("flash")!!, result)
            "record" -> {
                val mic = ContextCompat.checkSelfPermission(activity, Manifest.permission.RECORD_AUDIO)
                if (mic == PackageManager.PERMISSION_GRANTED) {
                    record(call, result, true)
                } else {
                    asking?.second?.error("denied", null, null)
                    asking = call to result
                    ActivityCompat.requestPermissions(activity, arrayOf(Manifest.permission.RECORD_AUDIO), MICROPHONE)
                }
            }
            "stopRecording" -> {
                val tape = recorder
                val ok = tape != null && endRecording()
                result.success(if (ok) front else null)
            }
            "zoom" -> {
                camera?.cameraControl?.setZoomRatio(call.argument<Double>("ratio")!!.toFloat())
                result.success(null)
            }
            "focus" -> {
                val x = call.argument<Double>("x")!!.toFloat()
                val p = SurfaceOrientedMeteringPointFactory(1f, 1f)
                    .createPoint(if (front) 1 - x else x, call.argument<Double>("y")!!.toFloat())
                camera?.cameraControl?.startFocusAndMetering(FocusMeteringAction.Builder(p).build())
                result.success(null)
            }
            "close" -> { close(); result.success(null) }
            "settings" -> {
                activity.startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", activity.packageName, null)))
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    fun onPermission(granted: Boolean) {
        val (call, result) = asking ?: return
        asking = null
        // Không cho dùng micro thì vẫn quay, chỉ là không có tiếng.
        if (call.method == "record") return record(call, result, granted)
        if (granted) open(call, result) else result.error("denied", null, null)
    }

    fun close() {
        waiting?.first?.success(null)
        waiting = null
        endRecording()
        provider?.unbindAll()
        camera = null
        capture = null
    }

    /**
     * Thêm một luồng hình đi thẳng vào bộ ghi. Dùng [Preview] vì bộ ba hình ngắm, phân tích, chụp ảnh
     * là tổ hợp mọi máy đều phải hỗ trợ.
     */
    private fun record(call: MethodCall, result: MethodChannel.Result, sound: Boolean) {
        val p = provider
        val c = camera
        if (p == null || c == null || recorder != null) return result.error("camera", "closed", null)
        val tall = ResolutionSelector.Builder().setAspectRatioStrategy(AspectRatioStrategy.RATIO_16_9_FALLBACK_AUTO_STRATEGY)
            .setResolutionStrategy(ResolutionStrategy(Size(1920, 1080), ResolutionStrategy.FALLBACK_RULE_CLOSEST_LOWER_THEN_HIGHER)).build()
        val use = Preview.Builder().setResolutionSelector(tall).build()
        var answered = false
        starting = {
            if (!answered) {
                answered = true
                result.error("camera", "closed", null)
            }
        }
        use.setSurfaceProvider(main) { request ->
            if (answered) return@setSurfaceProvider run { request.willNotProvideSurface() }
            answered = true
            try {
                val size = request.resolution
                val tape = Recorder(activity, call.argument("path")!!, size.width, size.height,
                    c.cameraInfo.getSensorRotationDegrees(Surface.ROTATION_0), sound)
                recorder = tape
                request.provideSurface(tape.surface, main) {}
                result.success(sound)
            } catch (e: Throwable) {
                Log.e("Camera", "record", e)
                request.willNotProvideSurface()
                p.unbind(use)
                stream = null
                result.error("camera", e.message, null)
            }
        }
        stream = use
        try {
            p.bindToLifecycle(activity, if (front) CameraSelector.DEFAULT_FRONT_CAMERA else CameraSelector.DEFAULT_BACK_CAMERA, use)
        } catch (e: Throwable) {
            Log.e("Camera", "record", e)
            stream = null
            if (!answered) {
                answered = true
                result.error("camera", e.message, null)
            }
        }
    }

    private fun endRecording(): Boolean {
        starting?.invoke()
        starting = null
        stream?.let { provider?.unbind(it) }
        stream = null
        val ok = recorder?.stop() ?: false
        recorder = null
        return ok
    }

    private fun open(call: MethodCall, result: MethodChannel.Result) {
        val future = ProcessCameraProvider.getInstance(activity)
        future.addListener({
            try {
                val p = future.get()
                provider = p
                close()
                val hasFront = p.hasCamera(CameraSelector.DEFAULT_FRONT_CAMERA)
                val hasBack = p.hasCamera(CameraSelector.DEFAULT_BACK_CAMERA)
                if (!hasFront && !hasBack) return@addListener result.error("none", null, null)
                front = if (call.argument<Boolean>("front")!!) hasFront else !hasBack
                val shape = AspectRatioStrategy.RATIO_4_3_FALLBACK_AUTO_STRATEGY
                val frames = ImageAnalysis.Builder()
                    .setResolutionSelector(ResolutionSelector.Builder().setAspectRatioStrategy(shape)
                        .setResolutionStrategy(ResolutionStrategy(Size(960, 720), ResolutionStrategy.FALLBACK_RULE_CLOSEST_HIGHER_THEN_LOWER)).build())
                    .setOutputImageFormat(ImageAnalysis.OUTPUT_IMAGE_FORMAT_RGBA_8888)
                    .setOutputImageRotationEnabled(true)
                    .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST).build()
                frames.setAnalyzer(worker, ::analyze)
                val shot = ImageCapture.Builder()
                    .setCaptureMode(ImageCapture.CAPTURE_MODE_MINIMIZE_LATENCY)
                    .setResolutionSelector(ResolutionSelector.Builder().setAspectRatioStrategy(shape).build()).build()
                val c = p.bindToLifecycle(activity,
                    if (front) CameraSelector.DEFAULT_FRONT_CAMERA else CameraSelector.DEFAULT_BACK_CAMERA, frames, shot)
                camera = c
                capture = shot
                result.success(mapOf(
                    "front" to front, "both" to (hasFront && hasBack), "flash" to c.cameraInfo.hasFlashUnit(),
                    "zoom" to (c.cameraInfo.zoomState.value?.maxZoomRatio ?: 1f).toDouble()))
            } catch (e: Throwable) {
                Log.e("Camera", "open", e)
                result.error("camera", e.message, null)
            }
        }, main)
    }

    private fun analyze(frame: ImageProxy) {
        val (result, faces) = waiting ?: return frame.close()
        waiting = null
        try {
            var bmp = frame.toBitmap()
            // Đủ nét cho màn hình ngắm; nhỏ hơn thì dò mặt và làm đẹp mượt hơn hẳn. Camera trước soi gương.
            val k = minOf(1f, 720f / minOf(bmp.width, bmp.height))
            if (front || k < 1f) {
                val m = Matrix().apply { setScale(if (front) -k else k, k) }
                bmp = Bitmap.createBitmap(bmp, 0, 0, bmp.width, bmp.height, m, true)
            }
            val found = if (faces) Detector.follow(bmp) else emptyList()
            val bytes = ByteArray(bmp.width * bmp.height * 4)
            bmp.copyPixelsToBuffer(ByteBuffer.wrap(bytes))
            val out = mapOf("bytes" to bytes, "width" to bmp.width, "height" to bmp.height, "faces" to found)
            main.execute { result.success(out) }
        } catch (e: Throwable) {
            Log.e("Camera", "frame", e)
            main.execute { result.success(null) }
        } finally {
            frame.close()
        }
    }

    private fun shoot(path: String, flash: String, result: MethodChannel.Result) {
        val shot = capture ?: return result.error("camera", "closed", null)
        shot.flashMode = when (flash) {
            "on" -> ImageCapture.FLASH_MODE_ON
            "auto" -> ImageCapture.FLASH_MODE_AUTO
            else -> ImageCapture.FLASH_MODE_OFF
        }
        val how = ImageCapture.Metadata().apply { isReversedHorizontal = front }
        shot.takePicture(ImageCapture.OutputFileOptions.Builder(File(path)).setMetadata(how).build(), worker,
            object : ImageCapture.OnImageSavedCallback {
                override fun onImageSaved(r: ImageCapture.OutputFileResults) = main.execute { result.success(null) }
                override fun onError(e: ImageCaptureException) {
                    Log.e("Camera", "shoot", e)
                    main.execute { result.error("camera", e.message, null) }
                }
            })
    }
}
