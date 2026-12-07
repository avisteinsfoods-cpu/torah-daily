package com.avi.torah_daily

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.os.Build
import android.widget.RemoteViews

class ShabbatWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        for (id in ids) manager.updateAppWidget(id, build(context))
        // The widget's regular refresh also keeps the lock screen and reminder up to date.
        Lock.maybeRun(context.applicationContext, false)
    }

    companion object {
        fun build(c: Context): RemoteViews {
            val v = RemoteViews(c.packageName, R.layout.widget_shabbat)
            val p = Store.next(c)
            if (p == null) {
                v.setTextViewText(R.id.w_title, "Torah Daily")
                v.setTextViewText(R.id.w_candles, "Open the app to load times")
                v.setTextViewText(R.id.w_havdalah, "")
                v.setTextViewText(R.id.w_count, "")
            } else {
                val loc = Store.location(c)
                v.setTextViewText(R.id.w_title, if (loc.isEmpty()) p.title else p.title + " · " + loc)
                v.setTextViewText(R.id.w_candles, "Candles  " + Store.dayTime(p.candles))
                v.setTextViewText(R.id.w_havdalah, "Havdalah  " + Store.dayTime(p.havdalah))
                v.setTextViewText(R.id.w_count, Store.countdown(p))
            }
            val launch = c.packageManager.getLaunchIntentForPackage(c.packageName)
            if (launch != null) {
                val flags = if (Build.VERSION.SDK_INT >= 23)
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                else PendingIntent.FLAG_UPDATE_CURRENT
                v.setOnClickPendingIntent(R.id.w_root, PendingIntent.getActivity(c, 0, launch, flags))
            }
            return v
        }

        fun refreshAll(c: Context) {
            val m = AppWidgetManager.getInstance(c)
            val ids = m.getAppWidgetIds(ComponentName(c, ShabbatWidget::class.java))
            for (id in ids) m.updateAppWidget(id, build(c))
        }
    }
}
