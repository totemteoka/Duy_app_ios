package com.honghoa.tidysafe

import android.content.ContentProviderOperation
import android.content.Context
import android.net.Uri
import android.provider.ContactsContract
import android.provider.ContactsContract.AggregationExceptions
import android.provider.ContactsContract.CommonDataKinds.Email
import android.provider.ContactsContract.CommonDataKinds.Organization
import android.provider.ContactsContract.CommonDataKinds.Phone
import android.provider.ContactsContract.CommonDataKinds.StructuredName
import android.provider.ContactsContract.Contacts
import android.provider.ContactsContract.Data
import android.provider.ContactsContract.DisplayNameSources
import android.provider.ContactsContract.RawContacts
import java.io.File

/** Đọc, gộp, xóa và sao lưu danh bạ. */
class ContactTools(context: Context) {
    private val resolver = context.contentResolver

    fun list(): List<Map<String, Any>> {
        val phones = HashMap<Long, MutableList<String>>()
        val emails = HashMap<Long, MutableList<String>>()
        val orgs = HashMap<Long, String>()
        resolver.query(
            Data.CONTENT_URI, arrayOf(Data.CONTACT_ID, Data.MIMETYPE, Data.DATA1), "${Data.MIMETYPE} IN (?,?,?)",
            arrayOf(Phone.CONTENT_ITEM_TYPE, Email.CONTENT_ITEM_TYPE, Organization.CONTENT_ITEM_TYPE), Data._ID,
        )?.use {
            while (it.moveToNext()) {
                val value = it.getString(2)?.trim() ?: continue
                if (value.isEmpty()) continue
                when (it.getString(1)) {
                    Phone.CONTENT_ITEM_TYPE -> phones.getOrPut(it.getLong(0)) { mutableListOf() }.let { l -> if (value !in l) l += value }
                    Email.CONTENT_ITEM_TYPE -> emails.getOrPut(it.getLong(0)) { mutableListOf() }.let { l -> if (value !in l) l += value }
                    else -> orgs.putIfAbsent(it.getLong(0), value)
                }
            }
        }
        val out = ArrayList<Map<String, Any>>()
        resolver.query(
            Contacts.CONTENT_URI,
            arrayOf(Contacts._ID, Contacts.LOOKUP_KEY, Contacts.DISPLAY_NAME_PRIMARY, Contacts.DISPLAY_NAME_SOURCE, Contacts.PHOTO_ID),
            null, null, Contacts.DISPLAY_NAME_PRIMARY,
        )?.use {
            while (it.moveToNext()) {
                val id = it.getLong(0)
                // Không có tên thì Android lấy tạm số điện thoại hay email làm tên hiển thị.
                val named = it.getInt(3) >= DisplayNameSources.NICKNAME
                out += mapOf(
                    "id" to Contacts.getLookupUri(id, it.getString(1)).toString(),
                    "name" to (if (named) it.getString(2) ?: "" else ""),
                    "org" to (orgs[id] ?: ""),
                    "phones" to (phones[id] ?: emptyList()),
                    "emails" to (emails[id] ?: emptyList()),
                    "photo" to !it.isNull(4),
                )
            }
        }
        return out
    }

    private fun find(id: String): Long {
        val uri = Contacts.lookupContact(resolver, Uri.parse(id)) ?: throw Problem("This contact is no longer on the phone.")
        return uri.lastPathSegment!!.toLong()
    }

    private fun parts(contact: Long): List<Long> {
        val out = ArrayList<Long>()
        resolver.query(
            RawContacts.CONTENT_URI, arrayOf(RawContacts._ID), "${RawContacts.CONTACT_ID}=? AND ${RawContacts.DELETED}=0",
            arrayOf("$contact"), RawContacts._ID,
        )?.use { while (it.moveToNext()) out += it.getLong(0) }
        return out
    }

    /** Liên kết thành một người, giống nút Merge của app Danh bạ. Không trường nào bị xóa. */
    fun merge(keep: String, others: List<String>) {
        val main = parts(find(keep))
        val all = (main + others.flatMap { parts(find(it)) }).distinct()
        val ops = ArrayList<ContentProviderOperation>()
        for (i in all.indices) for (j in i + 1 until all.size) {
            ops += ContentProviderOperation.newUpdate(AggregationExceptions.CONTENT_URI)
                .withValue(AggregationExceptions.TYPE, AggregationExceptions.TYPE_KEEP_TOGETHER)
                .withValue(AggregationExceptions.RAW_CONTACT_ID1, all[i])
                .withValue(AggregationExceptions.RAW_CONTACT_ID2, all[j])
                .build()
        }
        // Tên của liên hệ được giữ phải là tên hiển thị sau khi gộp.
        resolver.query(
            Data.CONTENT_URI, arrayOf(Data._ID),
            "${Data.MIMETYPE}=? AND ${Data.RAW_CONTACT_ID} IN (${main.joinToString()}) AND ${StructuredName.DISPLAY_NAME} IS NOT NULL",
            arrayOf(StructuredName.CONTENT_ITEM_TYPE), Data._ID,
        )?.use {
            if (it.moveToFirst()) ops += ContentProviderOperation.newUpdate(Data.CONTENT_URI)
                .withSelection("${Data._ID}=?", arrayOf("${it.getLong(0)}"))
                .withValue(Data.IS_SUPER_PRIMARY, 1).build()
        }
        resolver.applyBatch(ContactsContract.AUTHORITY, ops)
    }

    fun delete(ids: List<String>) {
        val ops = ArrayList<ContentProviderOperation>()
        for (id in ids) ops += ContentProviderOperation.newDelete(Uri.withAppendedPath(Contacts.CONTENT_URI, "${find(id)}")).build()
        for (part in ops.chunked(200)) resolver.applyBatch(ContactsContract.AUTHORITY, ArrayList(part))
    }

    /** Ghi mọi liên hệ ra file vCard. Mở lại file này là thêm được vào danh bạ. */
    fun backup(path: String): Int {
        val keys = ArrayList<String>()
        resolver.query(Contacts.CONTENT_URI, arrayOf(Contacts.LOOKUP_KEY), null, null, null)
            ?.use { while (it.moveToNext()) keys += it.getString(0) }
        val tmp = File("$path.tmp")
        try {
            tmp.outputStream().use { out ->
                for (k in keys) {
                    val uri = Uri.withAppendedPath(Contacts.CONTENT_VCARD_URI, Uri.encode(k))
                    resolver.openAssetFileDescriptor(uri, "r")!!.use { fd -> fd.createInputStream().use { it.copyTo(out) } }
                }
            }
            if (!tmp.renameTo(File(path))) throw Problem("The backup could not be saved.")
        } finally {
            tmp.delete()
        }
        return keys.size
    }
}
