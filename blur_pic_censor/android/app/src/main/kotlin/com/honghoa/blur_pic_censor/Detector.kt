package com.honghoa.blur_pic_censor

import android.graphics.Bitmap
import android.graphics.Point
import android.graphics.Rect
import com.google.android.gms.tasks.Tasks
import com.google.mlkit.vision.barcode.BarcodeScanning
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.face.FaceDetection
import com.google.mlkit.vision.face.FaceDetector
import com.google.mlkit.vision.face.FaceDetectorOptions
import com.google.mlkit.vision.face.FaceLandmark
import com.google.mlkit.vision.facemesh.FaceMesh
import com.google.mlkit.vision.facemesh.FaceMeshDetection
import com.google.mlkit.vision.facemesh.FaceMeshDetector
import com.google.mlkit.vision.facemesh.FaceMeshDetectorOptions
import com.google.mlkit.vision.segmentation.Segmentation
import com.google.mlkit.vision.segmentation.selfie.SelfieSegmenterOptions
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions

/** ML Kit bản đóng gói sẵn trong app: chạy trên máy, không cần mạng. Gọi từ luồng nền. */
object Detector {
    val faces: FaceDetector by lazy {
        FaceDetection.getClient(
            FaceDetectorOptions.Builder()
                .setPerformanceMode(FaceDetectorOptions.PERFORMANCE_MODE_ACCURATE)
                .setLandmarkMode(FaceDetectorOptions.LANDMARK_MODE_ALL)
                .setMinFaceSize(0.03f)
                .build())
    }

    /** Cho video: phải chạy hàng trăm khung hình nên dùng chế độ nhanh, không cần vị trí mắt. */
    val fastFaces: FaceDetector by lazy {
        FaceDetection.getClient(
            FaceDetectorOptions.Builder()
                .setPerformanceMode(FaceDetectorOptions.PERFORMANCE_MODE_FAST)
                .setMinFaceSize(0.03f)
                .build())
    }
    val text by lazy { TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS) }
    private val codes by lazy { BarcodeScanning.getClient() }

    private fun openMesh() = FaceMeshDetection.getClient(
        FaceMeshDetectorOptions.Builder().setUseCase(FaceMeshDetectorOptions.FACE_MESH).build())

    private var moving: FaceMeshDetector? = null

    /**
     * Bộ dò lưới nhớ vị trí mặt của ảnh trước (nó vốn để dò video), nên mỗi ảnh rời phải dùng bộ mới. ML Kit ngầm dùng
     * chung một bộ cho mọi nơi đang mở, nên phải đóng cả bộ của camera và video trước. Chỉ gọi khi đang giữ khóa.
     */
    private fun newMesh(): FaceMeshDetector {
        moving?.close()
        moving = null
        return openMesh()
    }

    /**
     * Lưới của các khung hình nối tiếp (camera, video). Giữ một bộ dò suốt lúc chạy: nó bám theo mặt giữa các khung
     * nên nhanh và đỡ rung. Dò trên bản thu nhỏ là đủ chính xác.
     */
    @Synchronized
    fun follow(frame: Bitmap): List<DoubleArray> {
        val k = minOf(1f, 720f / minOf(frame.width, frame.height))
        val bmp = if (k == 1f) frame else Bitmap.createScaledBitmap(
            frame, (frame.width * k).toInt(), (frame.height * k).toInt(), true)
        val live = moving ?: openMesh().also { moving = it }
        return Tasks.await(live.process(InputImage.fromBitmap(bmp, 0))).map { f ->
            val out = DoubleArray(468 * 2)
            for (p in f.allPoints) if (p.index < 468) {
                out[p.index * 2] = p.position.x.toDouble() / bmp.width
                out[p.index * 2 + 1] = p.position.y.toDouble() / bmp.height
            }
            out
        }
    }

    /**
     * Lưới 468 điểm của từng mặt (tối đa 6, mặt to trước): [x, y, ...] tỉ lệ 0..1 theo ảnh.
     * Cắt riêng từng mặt rồi mới dò, vì bộ dò lưới bỏ sót mặt nhỏ và mặt thứ ba trở đi.
     */
    @Synchronized
    fun meshes(bmp: Bitmap): List<List<Double>> {
        val found = Tasks.await(faces.process(InputImage.fromBitmap(bmp, 0)))
            .sortedByDescending { it.boundingBox.width() }.take(6)
        // Tùy ảnh mà bộ dò lưới hợp với khung rộng hay khít, nên thử lần lượt.
        val out = mutableListOf<List<Double>>()
        for (f in found) {
            val m = listOf(1f, 0.72f, 1.5f, 2.4f).firstNotNullOfOrNull { meshIn(bmp, f.boundingBox, it) } ?: continue
            // Hai khung chồng nhau có thể ra cùng một mặt: so vị trí đầu mũi với bề ngang mặt.
            val same = out.any {
                Math.hypot((it[8] - m[8]) * bmp.width, (it[9] - m[9]) * bmp.height) <
                    Math.abs(m[908] - m[468]) * bmp.width * 0.4
            }
            if (!same) out += m
        }
        // Bộ dò khung mặt đôi khi bỏ sót mặt mà bộ dò lưới vẫn thấy: dò thẳng trên cả tấm ảnh.
        return out.ifEmpty { wholeMeshes(bmp) }
    }

    private fun wholeMeshes(bmp: Bitmap): List<List<Double>> {
        for (side in listOf(960f, 1600f)) {
            val k = minOf(1f, side / maxOf(bmp.width, bmp.height))
            val small = Bitmap.createScaledBitmap(bmp, maxOf(1, (bmp.width * k).toInt()), maxOf(1, (bmp.height * k).toInt()), true)
            val all = newMesh().use { Tasks.await(it.process(InputImage.fromBitmap(small, 0))) }
            if (all.isNotEmpty()) return all.map { m ->
                m.allPoints.sortedBy { it.index }.flatMap {
                    listOf(it.position.x.toDouble() / small.width, it.position.y.toDouble() / small.height)
                }
            }
        }
        return emptyList()
    }

    private fun meshIn(bmp: Bitmap, b: Rect, wide: Float): List<Double>? {
        val half = (maxOf(b.width(), b.height()) * wide).toInt()
        val l = maxOf(0, b.centerX() - half)
        val t = maxOf(0, b.centerY() - half)
        val r = minOf(bmp.width, b.centerX() + half)
        val bt = minOf(bmp.height, b.centerY() + half)
        if (r - l < 8 || bt - t < 8) return null
        val part = Bitmap.createBitmap(bmp, l, t, r - l, bt - t)
        val k = (640f / maxOf(part.width, part.height)).coerceIn(0.1f, 4f)
        val crop = Bitmap.createScaledBitmap(
            part, maxOf(1, (part.width * k).toInt()), maxOf(1, (part.height * k).toInt()), true)
        val sx = part.width.toDouble() / crop.width
        val sy = part.height.toDouble() / crop.height
        // Trong khung cắt có thể lọt mặt người khác: lấy lưới gần tâm mặt đang xét nhất.
        fun off(m: FaceMesh) = Math.hypot(
            l + m.boundingBox.exactCenterX() * sx - b.exactCenterX(),
            t + m.boundingBox.exactCenterY() * sy - b.exactCenterY())
        val m = newMesh().use { Tasks.await(it.process(InputImage.fromBitmap(crop, 0))) }.minByOrNull { off(it) }
        if (m == null || off(m) > m.boundingBox.width() * sx * 0.5) return null
        return m.allPoints.sortedBy { it.index }.flatMap {
            listOf((l + it.position.x * sx) / bmp.width, (t + it.position.y * sy) / bmp.height)
        }
    }

    private val people by lazy {
        Segmentation.getClient(
            SelfieSegmenterOptions.Builder()
                .setDetectorMode(SelfieSegmenterOptions.SINGLE_IMAGE_MODE).build())
    }

    fun detect(bmp: Bitmap, kinds: Set<String>): List<Map<String, Any>> {
        val image = InputImage.fromBitmap(bmp, 0)
        val w = bmp.width.toDouble()
        val h = bmp.height.toDouble()
        fun flat(p: Array<Point>) = p.flatMap { listOf(it.x / w, it.y / h) }
        val out = mutableListOf<Map<String, Any>>()
        if ("faces" in kinds) {
            // Mỗi chế độ sót những mặt khác nhau nên chạy cả hai; bản kỹ đứng trước vì có vị trí mắt.
            val careful = Tasks.await(faces.process(image))
            val extra = Tasks.await(fastFaces.process(image)).filter { f ->
                careful.none { it.boundingBox.contains(f.boundingBox.centerX(), f.boundingBox.centerY()) }
            }
            for (f in careful + extra) {
                val item = mutableMapOf<String, Any>("kind" to "faces", "points" to flat(f.boundingBox.corners()))
                val l = f.getLandmark(FaceLandmark.LEFT_EYE)?.position
                val r = f.getLandmark(FaceLandmark.RIGHT_EYE)?.position
                if (l != null && r != null) {
                    // "Trái" của ML Kit là trái của người trong ảnh; phía Dart cần trái-sang-phải trên ảnh.
                    val (a, b) = if (l.x <= r.x) l to r else r to l
                    item["eyes"] = listOf(a.x / w, a.y / h, b.x / w, b.y / h)
                }
                out += item
            }
        }
        if ("text" in kinds) {
            for (line in Tasks.await(text.process(image)).textBlocks.flatMap { it.lines }) {
                val p = line.cornerPoints ?: line.boundingBox?.corners() ?: continue
                out += mapOf("kind" to "text", "points" to flat(p), "text" to line.text)
            }
        }
        if ("codes" in kinds) {
            for (c in Tasks.await(codes.process(image))) {
                val p = c.cornerPoints ?: c.boundingBox?.corners() ?: continue
                out += mapOf("kind" to "codes", "points" to flat(p))
            }
        }
        return out
    }

    private fun Rect.corners() =
        arrayOf(Point(left, top), Point(right, top), Point(right, bottom), Point(left, bottom))

    fun subjectMask(bmp: Bitmap): Map<String, Any>? {
        val mask = Tasks.await(people.process(InputImage.fromBitmap(bmp, 0)))
        val n = mask.width * mask.height
        val buf = mask.buffer.apply { rewind() }
        val out = ByteArray(n)
        var solid = 0
        for (i in 0 until n) {
            val v = (buf.float.coerceIn(0f, 1f) * 255).toInt()
            if (v > 127) solid++
            out[i] = v.toByte()
        }
        // Dưới 0,5% khung hình thì coi như không có ai.
        if (solid * 200L < n) return null
        return mapOf("width" to mask.width, "height" to mask.height, "bytes" to out)
    }
}
