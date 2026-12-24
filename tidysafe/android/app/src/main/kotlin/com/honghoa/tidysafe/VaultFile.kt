package com.honghoa.tidysafe

import java.io.DataInputStream
import java.io.DataOutputStream
import java.io.EOFException
import java.io.File
import java.io.InputStream
import java.io.OutputStream
import java.io.PushbackInputStream
import java.nio.ByteBuffer
import java.security.NoSuchAlgorithmException
import java.security.SecureRandom
import java.text.Normalizer
import javax.crypto.AEADBadTagException
import javax.crypto.Cipher
import javax.crypto.Mac
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.PBEKeySpec
import javax.crypto.spec.SecretKeySpec

/**
 * Định dạng file sao lưu két (.tidysafe). Chỉ dùng thư viện chuẩn để iOS sau này đọc được.
 *
 * Đầu file 36 byte: "TIDYSAFE", phiên bản (1), số vòng PBKDF2 (4), muối (16), tiền tố nonce (7).
 * Khóa AES-256 = PBKDF2-HMAC-SHA256(mật khẩu UTF-8). Thân chia khối 1 MB, mỗi khối AES-GCM với
 * nonce = tiền tố + số thứ tự (4) + cờ khối cuối (1), kèm cả đầu file làm dữ liệu xác thực. Nhờ vậy
 * sửa, đảo thứ tự hay cắt cụt file đều bị phát hiện.
 *
 * Nội dung: lặp lại [tên UTF, dài 8 byte, dữ liệu], kết thúc bằng tên rỗng.
 */
object VaultFile {
    const val ROUNDS = 600_000
    private const val MAX_ROUNDS = 5_000_000
    private const val HEAD = 36
    private const val BLOCK = 1 shl 20
    private const val TAG = 16
    private val magic = "TIDYSAFE".toByteArray()

    fun write(to: OutputStream, password: String, index: String, files: List<File>, rounds: Int = ROUNDS, onBytes: (Long) -> Unit = {}) {
        val salt = ByteArray(16)
        val prefix = ByteArray(7)
        SecureRandom().run { nextBytes(salt); nextBytes(prefix) }
        val head = ByteBuffer.allocate(HEAD).put(magic).put(1).putInt(rounds).put(salt).put(prefix).array()
        to.write(head)
        val out = DataOutputStream(Sealed(to, key(password, salt, rounds), head))
        val list = index.toByteArray()
        out.writeUTF("index.json")
        out.writeLong(list.size.toLong())
        out.write(list)
        val buffer = ByteArray(1 shl 16)
        for (f in files) {
            val size = f.length()
            out.writeUTF(f.name)
            out.writeLong(size)
            f.inputStream().use { copy(it, out, size, buffer, onBytes) }
        }
        out.writeUTF("")
        out.close()
    }

    /** Giải mã vào thư mục [dir]. Có lỗi thì những gì đã chép ra không đáng tin, bên gọi phải bỏ đi. */
    fun read(from: InputStream, password: String, dir: File, onBytes: (Long) -> Unit = {}) {
        val head = ByteArray(HEAD)
        try {
            DataInputStream(from).readFully(head)
        } catch (e: EOFException) {
            throw Problem("This is not a TidySafe backup.")
        }
        if (!head.copyOf(magic.size).contentEquals(magic)) throw Problem("This is not a TidySafe backup.")
        if (head[8].toInt() != 1) throw Problem("This backup needs a newer version of TidySafe.")
        val rounds = ByteBuffer.wrap(head, 9, 4).int
        if (rounds !in 1..MAX_ROUNDS) throw Problem("This backup is damaged.")
        try {
            val input = DataInputStream(Opened(from, key(password, head.copyOfRange(13, 29), rounds), head))
            val buffer = ByteArray(1 shl 16)
            while (true) {
                val name = input.readUTF()
                if (name.isEmpty()) break
                // Tên lạ có thể trỏ ra ngoài thư mục.
                if (name.startsWith(".") || name.any { it == '/' || it == '\\' }) throw Problem("This backup is damaged.")
                val size = input.readLong()
                File(dir, name).outputStream().use { copy(input, it, size, buffer, onBytes); it.fd.sync() }
            }
            if (input.read() != -1) throw Problem("This backup is damaged.")
        } catch (e: EOFException) {
            throw Problem("This backup is damaged.")
        }
    }

    private fun copy(from: InputStream, to: OutputStream, size: Long, buffer: ByteArray, onBytes: (Long) -> Unit) {
        if (size < 0) throw EOFException()
        var left = size
        while (left > 0) {
            val n = from.read(buffer, 0, minOf(left, buffer.size.toLong()).toInt())
            if (n < 0) throw EOFException()
            to.write(buffer, 0, n)
            left -= n
            onBytes(n.toLong())
        }
    }

    /** Đưa mật khẩu về một dạng Unicode, để chữ có dấu gõ ở máy nào cũng như nhau (iOS làm y hệt). */
    fun key(password: String, salt: ByteArray, rounds: Int) =
        systemKey(Normalizer.normalize(password, Normalizer.Form.NFC), salt, rounds)

    /** Bản của hệ thống nhanh hơn nhiều lần, nhưng chỉ có từ Android 8. */
    private fun systemKey(password: String, salt: ByteArray, rounds: Int): ByteArray = try {
        SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256")
            .generateSecret(PBEKeySpec(password.toCharArray(), salt, rounds, 256)).encoded
    } catch (e: NoSuchAlgorithmException) {
        slowKey(password, salt, rounds)
    }

    /** PBKDF2 một khối tự viết, cho Android 7. */
    fun slowKey(password: String, salt: ByteArray, rounds: Int): ByteArray {
        val mac = Mac.getInstance("HmacSHA256")
        mac.init(SecretKeySpec(password.toByteArray(), "HmacSHA256"))
        mac.update(salt)
        var u = mac.doFinal(byteArrayOf(0, 0, 0, 1))
        val out = u.copyOf()
        repeat(rounds - 1) {
            u = mac.doFinal(u)
            for (i in out.indices) out[i] = (out[i].toInt() xor u[i].toInt()).toByte()
        }
        return out
    }

    private class Blocks(key: ByteArray, private val head: ByteArray, private val mode: Int) {
        private val secret = SecretKeySpec(key, "AES")
        private val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        private var n = 0

        fun run(data: ByteArray, size: Int, last: Boolean): ByteArray {
            val nonce = ByteBuffer.allocate(12).put(head, HEAD - 7, 7).putInt(n++).put(if (last) 1 else 0).array()
            cipher.init(mode, secret, GCMParameterSpec(TAG * 8, nonce))
            cipher.updateAAD(head)
            return cipher.doFinal(data, 0, size)
        }
    }

    private class Sealed(private val to: OutputStream, key: ByteArray, head: ByteArray) : OutputStream() {
        private val blocks = Blocks(key, head, Cipher.ENCRYPT_MODE)
        private val buf = ByteArray(BLOCK)
        private var at = 0

        override fun write(b: Int) = write(byteArrayOf(b.toByte()), 0, 1)
        override fun write(b: ByteArray, off: Int, len: Int) {
            var i = off
            while (i < off + len) {
                // Chỉ ghi khối đầy khi biết còn dữ liệu, để khối cuối luôn mang cờ cuối.
                if (at == BLOCK) flushBlock(false)
                val k = minOf(off + len - i, BLOCK - at)
                System.arraycopy(b, i, buf, at, k)
                at += k
                i += k
            }
        }

        private fun flushBlock(last: Boolean) {
            to.write(blocks.run(buf, at, last))
            at = 0
        }

        override fun close() {
            flushBlock(true)
            to.flush()
        }
    }

    private class Opened(from: InputStream, key: ByteArray, head: ByteArray) : InputStream() {
        private val from = PushbackInputStream(from, 1)
        private val blocks = Blocks(key, head, Cipher.DECRYPT_MODE)
        private val sealed = ByteArray(BLOCK + TAG)
        private var open = ByteArray(0)
        private var at = 0
        private var ended = false
        private var first = true

        private fun fill(): Boolean {
            while (at == open.size) {
                if (ended) return false
                var n = 0
                while (n < sealed.size) {
                    val k = from.read(sealed, n, sealed.size - n)
                    if (k < 0) break
                    n += k
                }
                val more = if (n == sealed.size) from.read() else -1
                if (more >= 0) from.unread(more)
                ended = more < 0
                if (n < TAG) throw Problem("This backup is damaged.")
                open = try {
                    blocks.run(sealed, n, ended)
                } catch (e: AEADBadTagException) {
                    throw Problem(if (first) "Wrong password, or the backup is damaged." else "This backup is damaged.")
                }
                first = false
                at = 0
            }
            return true
        }

        override fun read(): Int = if (fill()) open[at++].toInt() and 255 else -1
        override fun read(b: ByteArray, off: Int, len: Int): Int {
            if (len == 0) return 0
            if (!fill()) return -1
            val k = minOf(len, open.size - at)
            System.arraycopy(open, at, b, off, k)
            at += k
            return k
        }
    }
}
