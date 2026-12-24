package com.honghoa.tidysafe

import org.junit.Assert.*
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.Random

class VaultFileTest {
    @get:Rule val tmp = TemporaryFolder()
    private val block = (1 shl 20) + 16

    private fun data(name: String, size: Int) =
        File(tmp.root, name).apply { writeBytes(ByteArray(size).also { Random(size.toLong()).nextBytes(it) }) }

    private fun sealed(files: List<File>, password: String = "mật khẩu 123") =
        ByteArrayOutputStream().also { VaultFile.write(it, password, "{\"a\":1}", files, 10) }.toByteArray()

    private fun problem(bytes: ByteArray, password: String = "mật khẩu 123"): String {
        try {
            VaultFile.read(bytes.inputStream(), password, tmp.newFolder())
        } catch (e: Problem) {
            return e.message!!
        }
        return "none"
    }

    @Test fun roundTrip() {
        // Có file rỗng, và tổng vừa khít bội số của khối 1 MB.
        for (extra in listOf(0, 1, 1048576 - 100, 1048576, 3000000)) {
            val files = listOf(data("a.jpg", 1000), data("empty.mp4", 0), data("b$extra.pdf", extra))
            val out = tmp.newFolder()
            VaultFile.read(sealed(files).inputStream(), "mật khẩu 123", out)
            assertEquals("{\"a\":1}", File(out, "index.json").readText())
            for (f in files) assertArrayEquals(f.readBytes(), File(out, f.name).readBytes())
        }
    }

    @Test fun exactBlockBoundary() {
        // 10+2+8+7 (index) + 1+... : dò kích thước để phần rõ vừa đúng một khối.
        val base = sealed(listOf(data("x.bin", 0))).size - 36 - 16
        val s = sealed(listOf(data("x.bin", 1048576 - base)))
        assertEquals(36 + block, s.size)
        assertEquals("none", problem(s))
    }

    @Test fun rejectsBadInput() {
        val good = sealed(listOf(data("a.jpg", 2500000)))
        assertEquals("none", problem(good))
        assertEquals("Wrong password, or the backup is damaged.", problem(good, "khác"))
        assertEquals("This is not a TidySafe backup.", problem(ByteArray(10)))
        assertEquals("This is not a TidySafe backup.", problem(ByteArray(5000)))
        for (at in listOf(12, 20, 33, 500, 36 + block + 9, good.size - 1)) {
            assertNotEquals("byte $at", "none", problem(good.clone().also { it[at] = (it[at] + 1).toByte() }))
        }
        // Cắt đúng ranh giới khối, đảo hai khối, thêm rác ở cuối.
        assertNotEquals("none", problem(good.copyOf(36 + block)))
        assertNotEquals("none", problem(good.copyOf(36 + 2 * block)))
        val swapped = good.copyOfRange(0, 36) + good.copyOfRange(36 + block, 36 + 2 * block) + good.copyOfRange(36, 36 + block) +
            good.copyOfRange(36 + 2 * block, good.size)
        assertNotEquals("none", problem(swapped))
        assertNotEquals("none", problem(good + ByteArray(30)))
    }

    /** RFC 7914 mục 11: PBKDF2-HMAC-SHA256, lấy 32 byte đầu. */
    @Test fun keyMatchesStandard() {
        fun hex(b: ByteArray) = b.joinToString("") { "%02x".format(it) }
        for (key in listOf(VaultFile::key, VaultFile::slowKey)) {
            assertEquals("55ac046e56e3089fec1691c22544b605f94185216dde0465e68b9d57c20dacbc", hex(key("passwd", "salt".toByteArray(), 1)))
            assertEquals("4ddcd8f60b98be21830cee5ef22701f9641a4418d04c0414aeff08876b34ab56", hex(key("Password", "NaCl".toByteArray(), 80000)))
        }
        val salt = ByteArray(16) { it.toByte() }
        assertEquals(hex(VaultFile.slowKey("mật khẩu 🔒", salt, 500)), hex(VaultFile.key("mật khẩu 🔒", salt, 500)))
    }

    /** Bản mẫu này cũng nằm trong ios/RunnerTests/RunnerTests.swift: hai bên phải cùng đọc được. */
    @Test fun readsSharedSample() {
        val sample = "VElEWVNBRkUBAAAACkVMbdgFe/0NXKgwOaZnTFqpQEQwoawq5gZz5ryFAW2EG3Vn9tpYzbzQulx9RpB1ke4UyrbYtPV0ITEjILVGJG00VxgrkJXY2LIch/Noevwg7dcDrB0s8nrkIPf+oj8z0w6/y4wlpjZlKgjMx75r"
        val out = tmp.newFolder()
        VaultFile.read(java.util.Base64.getDecoder().decode(sample).inputStream(), "mật khẩu 123", out)
        assertEquals("{\"a\":1}", File(out, "index.json").readText())
        assertEquals("Hello", File(out, "note.txt").readText())
        assertEquals(0, File(out, "empty.jpg").length())
    }

    /** Chữ có dấu gõ kiểu dựng sẵn hay tổ hợp đều ra một khóa. */
    @Test fun passwordAccentsMatch() {
        val apart = java.text.Normalizer.normalize("mật khẩu 123", java.text.Normalizer.Form.NFD)
        assertNotEquals("mật khẩu 123", apart)
        assertEquals("none", problem(sealed(listOf(data("a.jpg", 10)), apart)))
    }
}
