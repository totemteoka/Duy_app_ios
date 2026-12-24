package com.honghoa.tidysafe

import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.net.Uri
import android.os.ParcelFileDescriptor
import android.provider.DocumentsContract
import android.provider.OpenableColumns
import com.google.mlkit.vision.documentscanner.GmsDocumentScannerOptions
import com.google.mlkit.vision.documentscanner.GmsDocumentScanning
import com.google.mlkit.vision.documentscanner.GmsDocumentScanningResult
import java.io.File
import java.util.concurrent.Executors
import kotlin.math.max

/** Quét giấy tờ và sao lưu két. Việc sao lưu lâu nên chạy trên luồng riêng. */
class VaultTools(private val activity: MainActivity, private val asker: Asker, private val progress: (Double) -> Unit) {
    private val resolver = activity.applicationContext.contentResolver
    private val worker = Executors.newSingleThreadExecutor()

    fun close() = worker.shutdown()

    /** Mở trình quét của Google Play services; nó tự lo máy ảnh nên app không cần quyền máy ảnh. */
    fun scan(dir: String, name: String, reply: Reply) {
        val options = GmsDocumentScannerOptions.Builder()
            .setGalleryImportAllowed(true)
            .setPageLimit(50)
            .setResultFormats(GmsDocumentScannerOptions.RESULT_FORMAT_PDF)
            .setScannerMode(GmsDocumentScannerOptions.SCANNER_MODE_FULL)
            .build()
        GmsDocumentScanning.getClient(options).getStartScanIntent(activity)
            .addOnSuccessListener { sender ->
                reply.guard {
                    asker.launch(sender) { ok, data ->
                        val pdf = if (ok) GmsDocumentScanningResult.fromActivityResultIntent(data)?.pdf else null
                        if (pdf == null) reply.ok() else worker.execute { reply.run { keep(pdf.uri, pdf.pageCount, dir, name) } }
                    }
                }
            }
            .addOnFailureListener {
                android.util.Log.w("TidySafe", it)
                reply.fail(Problem("The scanner could not start. It needs an up-to-date Google Play services and an internet connection the first time."))
            }
    }

    private fun keep(uri: Uri, pages: Int, dir: String, name: String): Map<String, Any> {
        val file = File(dir, "$name.pdf")
        try {
            val input = resolver.openInputStream(uri) ?: throw Problem("The scan could not be read.")
            input.use { i -> file.outputStream().use { o -> i.copyTo(o); o.fd.sync() } }
            if (file.length() == 0L) throw Problem("The scan could not be read.")
        } catch (e: Exception) {
            file.delete()
            throw e
        }
        // Đừng để lại bản không khóa trong bộ nhớ đệm: bỏ cả thư mục mà trình quét vừa trả kết quả vào.
        if (uri.scheme == "file") uri.path?.let { p ->
            val cache = activity.cacheDir.canonicalFile
            File(p).canonicalFile.takeIf { it.startsWith(cache) }?.let { cache.resolve(it.relativeTo(cache).path.split(File.separatorChar)[0]).deleteRecursively() }
        }
        if (BuildConfig.DEBUG) {
            android.util.Log.d("TidySafe", "scan $uri; left: " + activity.cacheDir.walk().filter { it.isFile && it.extension in setOf("pdf", "jpg", "jpeg", "png") }.toList())
        }
        return mapOf("file" to file.name, "bytes" to file.length(), "pages" to pages)
    }

    /** Mở bảng chọn nơi lưu của hệ thống. Trả về địa chỉ, null nếu người dùng thôi. */
    fun create(name: String, reply: Reply) = pick(
        Intent(Intent.ACTION_CREATE_DOCUMENT).setType("application/octet-stream").putExtra(Intent.EXTRA_TITLE, name), reply)

    fun choose(reply: Reply) = pick(Intent(Intent.ACTION_OPEN_DOCUMENT).setType("*/*"), reply)

    private fun pick(intent: Intent, reply: Reply) =
        asker.launch(intent.addCategory(Intent.CATEGORY_OPENABLE)) { ok, data -> reply.ok(if (ok) data?.data?.toString() else null) }

    fun write(to: String, dir: String, names: List<String>, index: String, password: String, reply: Reply) = worker.execute {
        reply.run {
            val uri = Uri.parse(to)
            val files = names.map { File(dir, it) }
            try {
                val out = resolver.openOutputStream(uri, "wt") ?: throw Problem("The backup could not be saved there.")
                out.use { VaultFile.write(it, password, index, files, onBytes = meter(files.sumOf(File::length))) }
            } catch (e: Exception) {
                // Bản dở dang dễ bị tưởng là bản tốt.
                runCatching { DocumentsContract.deleteDocument(resolver, uri) }
                throw if (e is Problem) e else Problem("The backup could not be saved. Check the free space and try again.").apply { initCause(e) }
            }
            files.sumOf(File::length)
        }
    }

    fun read(from: String, dir: String, password: String, reply: Reply) = worker.execute {
        reply.run {
            val uri = Uri.parse(from)
            val size = resolver.query(uri, arrayOf(OpenableColumns.SIZE), null, null, null)?.use {
                if (it.moveToFirst() && !it.isNull(0)) it.getLong(0) else 0L
            } ?: 0L
            if (size + 50_000_000 > File(dir).usableSpace) throw Problem("There is not enough free space to restore this backup.")
            val input = resolver.openInputStream(uri) ?: throw Problem("The backup could not be opened.")
            input.use { VaultFile.read(it.buffered(1 shl 16), password, File(dir), meter(size)) }
            true
        }
    }

    private fun meter(total: Long): (Long) -> Unit {
        var done = 0L
        var shown = 0L
        return {
            done += it
            if (total > 0 && done - shown > total / 100) {
                shown = done
                Reply.main.post { progress(minOf(1.0, done.toDouble() / total)) }
            }
        }
    }
}

object Pdf {
    private fun <T> open(path: String, job: (PdfRenderer) -> T): T =
        ParcelFileDescriptor.open(File(path), ParcelFileDescriptor.MODE_READ_ONLY).use { f -> PdfRenderer(f).use(job) }

    fun pages(path: String): Int = open(path) { it.pageCount }

    fun page(path: String, index: Int, side: Int): Bitmap = open(path) { pdf ->
        pdf.openPage(index).use { p ->
            val k = side.toDouble() / max(p.width, p.height)
            val b = Bitmap.createBitmap(max(1, (p.width * k).toInt()), max(1, (p.height * k).toInt()), Bitmap.Config.ARGB_8888)
            b.eraseColor(Color.WHITE)
            p.render(b, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
            b
        }
    }
}
