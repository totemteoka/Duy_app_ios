package com.honghoa.tidysafe

import android.Manifest
import android.app.PendingIntent
import android.content.Intent
import android.content.IntentSender
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.view.WindowManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

/** Cổng duy nhất giữa Dart và máy. Phía Dart: lib/services/device.dart. */
class DeviceChannel(private val activity: MainActivity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "tidysafe/device")
    private val worker = Executors.newSingleThreadExecutor()
    private val thumbs = Executors.newFixedThreadPool(3)
    val asker = Asker(activity)
    private val photos = PhotoTools(activity, asker)
    val video = VideoTools(activity) { channel.invokeMethod("video.progress", it) }
    private val vault = VaultTools(activity, asker) { channel.invokeMethod("video.progress", it) }
    private val contacts = ContactTools(activity.applicationContext)
    private val calendar = CalendarTools(activity.applicationContext)

    init {
        channel.setMethodCallHandler { call, result -> handle(call, Reply(result)) }
    }

    fun close() {
        channel.setMethodCallHandler(null)
        video.close()
        vault.close()
        worker.shutdown()
        thumbs.shutdown()
    }

    private fun handle(call: MethodCall, reply: Reply) {
        val id = call.argument<String>("id") ?: ""
        val ids = call.argument<List<String>>("ids") ?: emptyList()
        val path = call.argument<String>("path") ?: ""
        val size = call.argument<Int>("size") ?: 400
        val quality = call.argument<String>("quality") ?: "medium"

        fun work(job: () -> Any?) = worker.execute { reply.run(job) }
        try {
            when (call.method) {
                "device.sdk" -> reply.ok(Build.VERSION.SDK_INT)
                "device.settings" -> {
                    activity.startActivity(
                        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", activity.packageName, null))
                    )
                    reply.ok()
                }
                // Két đang mở thì cấm chụp màn hình và che ảnh ở danh sách app đang mở.
                "device.secure" -> {
                    val flag = WindowManager.LayoutParams.FLAG_SECURE
                    if (call.argument<Boolean>("on") == true) activity.window.addFlags(flag)
                    else activity.window.clearFlags(flag)
                    reply.ok()
                }

                "photos.status" -> reply.ok(asker.status(Asker.PHOTOS))
                "photos.request", "photos.manage" -> asker.request(Asker.PHOTOS, reply)
                "photos.list" -> work { photos.list() }
                "photos.analyze" -> work { photos.analyze(ids) }
                "photos.thumb" -> thumbs.execute { reply.run { photos.thumb(id, size) } }
                "photos.delete" -> photos.delete(ids, reply, worker)
                "photos.export" -> work { photos.export(id, path(call, "dir"), path(call, "name")) }
                "photos.restore" -> work {
                    photos.save(path, call.argument<Boolean>("video") == true, (call.argument<Number>("created"))?.toLong() ?: 0)
                    true
                }

                "photos.shrink" -> work { photos.shrink(id, path(call, "level") == "small") }
                "photos.discard" -> work { photos.discard(ids); true }

                "vault.scan" -> vault.scan(path(call, "dir"), path(call, "name"), reply)
                "vault.create" -> vault.create(path(call, "name"), reply)
                "vault.choose" -> vault.choose(reply)
                "vault.write" -> vault.write(path(call, "uri"), path(call, "dir"),
                    call.argument<List<String>>("files")!!, path(call, "index"), path(call, "password"), reply)
                "vault.read" -> vault.read(path(call, "uri"), path(call, "dir"), path(call, "password"), reply)
                "pdf.pages" -> thumbs.execute { reply.run { Pdf.pages(path) } }
                "pdf.page" -> thumbs.execute { reply.run { Pictures.jpeg(Pdf.page(path, call.argument<Int>("page")!!, size)) } }

                "video.play" -> video.play(if (id.isNotEmpty()) Uri.parse(id) else Uri.parse("file://$path"), id.isEmpty(), reply)
                "video.estimate" -> work { video.estimate(Uri.parse(id), quality) }
                "video.compress" -> video.compress(Uri.parse(id), quality, path, reply)
                "video.cancel" -> { video.cancel(); reply.ok() }
                "video.save" -> work { photos.save(path, true, photos.takenAt(id)); true }

                "contacts.status" -> reply.ok(asker.status(Asker.CONTACTS))
                "contacts.request" -> asker.request(Asker.CONTACTS, reply)
                "contacts.list" -> work { contacts.list() }
                "contacts.merge" -> work { contacts.merge(call.argument<String>("keep")!!, call.argument<List<String>>("others")!!) }
                "contacts.delete" -> work { contacts.delete(ids) }
                "contacts.backup" -> work { contacts.backup(path) }

                "calendar.status" -> reply.ok(asker.status(Asker.CALENDAR))
                "calendar.request" -> asker.request(Asker.CALENDAR, reply)
                "calendar.list" -> work { calendar.list(call.argument<Number>("before")!!.toLong()) }
                "calendar.delete" -> work { calendar.delete(ids) }

                "disk.info" -> work { Files.disk(activity) }
                // Android đã mã hóa vùng riêng của app, không cần khóa từng file.
                "file.protect" -> reply.ok()
                "file.image" -> thumbs.execute {
                    reply.run { Pictures.file(path, size, call.argument<Boolean>("video") == true)?.let(Pictures::jpeg) }
                }
                else -> reply.missing()
            }
        } catch (e: Throwable) {
            reply.fail(e)
        }
    }

    private fun path(call: MethodCall, key: String) = call.argument<String>(key) ?: throw Problem("Missing $key")
}

/** Lỗi có câu chữ dành cho người dùng. */
class Problem(message: String) : Exception(message)

/** Trả lời Dart trên luồng chính, và chỉ một lần. */
class Reply(private val result: MethodChannel.Result) {
    private val done = AtomicBoolean()

    private fun send(job: (MethodChannel.Result) -> Unit) {
        if (done.compareAndSet(false, true)) main.post { job(result) }
    }

    fun ok(value: Any? = null) = send { it.success(if (value == Unit) null else value) }
    fun missing() = send { it.notImplemented() }
    fun fail(e: Throwable) {
        android.util.Log.w("TidySafe", e)
        // Lỗi của hệ thống thường khó hiểu, nên chỉ đưa ra câu do app viết; Dart tự có câu chung.
        send { it.error("device", (e as? Problem)?.message, null) }
    }

    /** Chạy một việc sẽ tự trả lời sau; chỉ bắt lỗi. */
    fun guard(job: () -> Unit) = try { job() } catch (e: Throwable) { fail(e) }
    fun run(job: () -> Any?) = try { ok(job()) } catch (e: Throwable) { fail(e) }

    companion object { val main = Handler(Looper.getMainLooper()) }
}

/** Xin quyền và mở các bảng hỏi của hệ thống. */
class Asker(private val activity: MainActivity) {
    private val prefs = activity.getSharedPreferences("device", 0)
    private var waiting: Pair<Int, Reply>? = null
    private var onDone: ((Boolean, Intent?) -> Unit)? = null

    private fun has(name: String) =
        ContextCompat.checkSelfPermission(activity, name) == PackageManager.PERMISSION_GRANTED

    private fun names(area: Int): List<String> = when (area) {
        CONTACTS -> listOf(Manifest.permission.READ_CONTACTS, Manifest.permission.WRITE_CONTACTS)
        CALENDAR -> listOf(Manifest.permission.READ_CALENDAR, Manifest.permission.WRITE_CALENDAR)
        else -> buildList {
            if (Build.VERSION.SDK_INT >= 33) {
                add(Manifest.permission.READ_MEDIA_IMAGES)
                add(Manifest.permission.READ_MEDIA_VIDEO)
            } else {
                add(Manifest.permission.READ_EXTERNAL_STORAGE)
                if (Build.VERSION.SDK_INT <= 29) add(Manifest.permission.WRITE_EXTERNAL_STORAGE)
            }
        }
    }

    fun status(area: Int): String {
        val need = names(area)
        if (need.all(::has)) return "full"
        if (area == PHOTOS && Build.VERSION.SDK_INT >= 34 && has(Manifest.permission.READ_MEDIA_VISUAL_USER_SELECTED)) return "limited"
        // Đã hỏi mà hệ thống không cho hỏi lại nữa thì chỉ còn cách vào Cài đặt.
        val again = need.any { !has(it) && ActivityCompat.shouldShowRequestPermissionRationale(activity, it) }
        return if (prefs.getBoolean("asked$area", false) && !again) "denied" else "ask"
    }

    fun request(area: Int, reply: Reply) {
        if (waiting != null) return reply.ok(status(area))
        waiting = area to reply
        prefs.edit().putBoolean("asked$area", true).apply()
        val all = names(area).toMutableList()
        if (area == PHOTOS) {
            // Thiếu quyền này thì Android xóa vị trí chụp khỏi bản chép vào két.
            if (Build.VERSION.SDK_INT >= 29) all += Manifest.permission.ACCESS_MEDIA_LOCATION
            if (Build.VERSION.SDK_INT >= 34) all += Manifest.permission.READ_MEDIA_VISUAL_USER_SELECTED
        }
        ActivityCompat.requestPermissions(activity, all.toTypedArray(), CODE + area)
    }

    fun onPermissions(code: Int): Boolean {
        val (area, reply) = waiting ?: return false
        if (code != CODE + area) return false
        waiting = null
        reply.ok(status(area))
        return true
    }

    /** Mở bảng hỏi của hệ thống; true là người dùng đồng ý. */
    fun confirm(ask: PendingIntent, then: (Boolean) -> Unit) = launch(ask.intentSender) { ok, _ -> then(ok) }

    fun launch(sender: IntentSender, then: (Boolean, Intent?) -> Unit) = open(then) {
        @Suppress("DEPRECATION")
        activity.startIntentSenderForResult(sender, CONFIRM, null, 0, 0, 0)
    }

    fun launch(intent: Intent, then: (Boolean, Intent?) -> Unit) = open(then) {
        @Suppress("DEPRECATION")
        activity.startActivityForResult(intent, CONFIRM)
    }

    private fun open(then: (Boolean, Intent?) -> Unit, start: () -> Unit) {
        if (onDone != null) return then(false, null)
        onDone = then
        try {
            start()
        } catch (e: Exception) {
            onDone = null
            throw e
        }
    }

    fun onResult(code: Int, result: Int, data: Intent?): Boolean {
        if (code != CONFIRM) return false
        val then = onDone
        onDone = null
        then?.invoke(result == android.app.Activity.RESULT_OK, data)
        return true
    }

    companion object {
        const val PHOTOS = 1
        const val CONTACTS = 2
        const val CALENDAR = 3
        private const val CODE = 7100
        private const val CONFIRM = 7200
    }
}
