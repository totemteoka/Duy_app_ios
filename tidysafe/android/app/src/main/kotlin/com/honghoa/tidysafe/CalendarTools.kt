package com.honghoa.tidysafe

import android.content.ContentProviderOperation
import android.content.ContentUris
import android.content.Context
import android.provider.CalendarContract
import android.provider.CalendarContract.Attendees
import android.provider.CalendarContract.Events

/** Tìm và xóa sự kiện đã qua trong lịch. */
class CalendarTools(context: Context) {
    private val resolver = context.contentResolver

    /** Chỉ lấy sự kiện xóa được mà không ảnh hưởng ai: lịch cho sửa, không lặp lại, không có khách mời. */
    fun list(before: Long): List<Map<String, Any>> {
        val guests = HashMap<Long, MutableSet<String>>()
        resolver.query(Attendees.CONTENT_URI, arrayOf(Attendees.EVENT_ID, Attendees.ATTENDEE_EMAIL), null, null, null)?.use {
            while (it.moveToNext()) guests.getOrPut(it.getLong(0)) { mutableSetOf() } += (it.getString(1) ?: "").lowercase()
        }
        val out = ArrayList<Map<String, Any>>()
        resolver.query(
            Events.CONTENT_URI,
            arrayOf(Events._ID, Events.TITLE, Events.CALENDAR_DISPLAY_NAME, Events.DTSTART, Events.OWNER_ACCOUNT),
            "${Events.DELETED}=0 AND ${Events.DTEND} IS NOT NULL AND ${Events.DTEND}<? AND ${Events.RRULE} IS NULL AND " +
                "${Events.RDATE} IS NULL AND ${Events.ORIGINAL_ID} IS NULL AND ${Events.CALENDAR_ACCESS_LEVEL}>=?",
            arrayOf("$before", "${CalendarContract.Calendars.CAL_ACCESS_CONTRIBUTOR}"), null,
        )?.use {
            while (it.moveToNext()) {
                val id = it.getLong(0)
                // Google hay ghi chính chủ lịch là một khách mời, trường hợp đó vẫn xóa được.
                if (guests[id]?.any { g -> g != (it.getString(4) ?: "").lowercase() } == true) continue
                out += mapOf(
                    "id" to "$id", "title" to (it.getString(1) ?: ""), "calendar" to (it.getString(2) ?: ""), "start" to it.getLong(3),
                )
            }
        }
        return out
    }

    fun delete(ids: List<String>): Int = ids.chunked(200).sumOf { part ->
        val ops = ArrayList(part.map {
            ContentProviderOperation.newDelete(ContentUris.withAppendedId(Events.CONTENT_URI, it.toLong())).build()
        })
        resolver.applyBatch(CalendarContract.AUTHORITY, ops).sumOf { r -> r.count ?: 0 }
    }
}
