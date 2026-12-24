package com.honghoa.tidysafe

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

/** Widget dung lượng trống trên màn hình chính. */
class StorageWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val d = Files.disk(context)
        val total = d["total"]!!
        val free = d["free"]!!
        val views = RemoteViews(context.packageName, R.layout.storage_widget).apply {
            setTextViewText(R.id.free, text(free))
            setTextViewText(R.id.total, "free of ${text(total)}")
            setProgressBar(R.id.bar, 100, if (total > 0) (100 - free * 100 / total).toInt() else 0, false)
            setOnClickPendingIntent(
                R.id.root,
                PendingIntent.getActivity(
                    context, 0, Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK), PendingIntent.FLAG_IMMUTABLE,
                ),
            )
        }
        manager.updateAppWidget(ids, views)
    }

    private fun text(bytes: Long): String {
        val gb = bytes / 1e9
        return if (gb >= 100) "${gb.toInt()} GB" else String.format(java.util.Locale.US, "%.1f GB", gb)
    }
}
