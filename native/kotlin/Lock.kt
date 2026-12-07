package com.avi.torah_daily

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.WallpaperManager
import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Shader
import android.graphics.Typeface
import android.os.Build
import android.text.Layout
import android.text.StaticLayout
import android.text.TextPaint
import java.util.Calendar

/** Lock screen wallpaper with Shabbat times, and the Friday reminder. */
object Lock {
    private const val CHANNEL = "shabbat_reminder"

    /** Wake up about once an hour so the lock screen and reminder stay current. */
    fun schedule(c: Context) {
        val am = c.getSystemService(Context.ALARM_SERVICE) as android.app.AlarmManager
        val i = android.content.Intent(c, DailyReceiver::class.java)
        val flags = if (Build.VERSION.SDK_INT >= 23)
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        else PendingIntent.FLAG_UPDATE_CURRENT
        val pi = PendingIntent.getBroadcast(c, 2, i, flags)
        am.setInexactRepeating(android.app.AlarmManager.RTC, System.currentTimeMillis() + 60000L,
            android.app.AlarmManager.INTERVAL_HOUR, pi)
    }

    fun maybeRun(c: Context, force: Boolean) {
        Thread {
            try {
                val d = Store.data(c) ?: return@Thread
                val p = Store.next(c) ?: return@Thread
                val prefs = Store.prefs(c)
                if (d.optBoolean("autoWallpaper", false)) {
                    val mode = if (Store.isShabbatMode(p)) "shabbat" else "daily"
                    val key = Store.today() + "|" + mode + "|" + d.optString("version", "")
                    if (force || prefs.getString("wpKey", "") != key) {
                        if (applyWallpaper(c)) prefs.edit().putString("wpKey", key).apply()
                    }
                }
                if (d.optBoolean("notify", true)) maybeNotify(c, p)
            } catch (e: Exception) {
                // never crash the widget or app over this
            }
        }.start()
    }

    fun applyWallpaper(c: Context): Boolean {
        if (Build.VERSION.SDK_INT < 24) return false
        val p = Store.next(c) ?: return false
        val bmp = render(c, p, Store.isShabbatMode(p))
        WallpaperManager.getInstance(c).setBitmap(bmp, null, true, WallpaperManager.FLAG_LOCK)
        return true
    }

    private fun render(c: Context, p: Period, shabbat: Boolean): Bitmap {
        val dm = c.resources.displayMetrics
        val w = dm.widthPixels
        val h = dm.heightPixels
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val cv = Canvas(bmp)

        val bg = Paint()
        bg.shader = LinearGradient(0f, 0f, 0f, h.toFloat(),
            intArrayOf(Color.parseColor("#0A1024"), Color.parseColor("#1D2B55"), Color.parseColor("#3A2E5C")),
            null, Shader.TileMode.CLAMP)
        cv.drawRect(0f, 0f, w.toFloat(), h.toFloat(), bg)

        // soft glow behind the times
        val glow = Paint(Paint.ANTI_ALIAS_FLAG)
        glow.color = Color.parseColor("#22D4AF37")
        cv.drawCircle(w / 2f, h * 0.55f, w * 0.55f, glow)

        val gold = Color.parseColor("#D4AF37")
        val soft = Color.parseColor("#B8C0D8")
        val serif = Typeface.create(Typeface.SERIF, Typeface.BOLD)

        fun text(s: String, y: Float, size: Float, color: Int, tf: Typeface = Typeface.DEFAULT) {
            val tp = Paint(Paint.ANTI_ALIAS_FLAG)
            tp.color = color
            tp.textSize = size
            tp.typeface = tf
            tp.textAlign = Paint.Align.CENTER
            cv.drawText(s, w / 2f, y, tp)
        }

        val u = w / 100f
        var y = h * 0.40f
        if (shabbat) {
            text("שבת שלום", y, u * 8f, gold, serif)
            y += u * 8f
            text(p.title, y, u * 5f, Color.WHITE, serif)
            y += u * 11f
            text("CANDLE LIGHTING", y, u * 3.2f, soft)
            y += u * 8f
            text(Store.dayTime(p.candles), y, u * 7.5f, Color.WHITE, Typeface.DEFAULT_BOLD)
            y += u * 9f
            text("SHABBAT ENDS", y, u * 3.2f, soft)
            y += u * 8f
            text(Store.dayTime(p.havdalah), y, u * 7.5f, Color.WHITE, Typeface.DEFAULT_BOLD)
        } else {
            val z = Store.zmanimToday(c)
            text("תפילות היום", y, u * 7f, gold, serif)
            if (z != null) {
                fun t(ms: Long) = if (ms > 0) Store.time(ms) else "–"
                y += u * 11f
                text("SHACHARIS", y, u * 3.2f, soft)
                y += u * 7f
                text(t(z.netz) + " – " + t(z.sofTefillah), y, u * 6.2f, Color.WHITE, Typeface.DEFAULT_BOLD)
                y += u * 9f
                text("MINCHA", y, u * 3.2f, soft)
                y += u * 7f
                text(t(z.minchaGedola) + " – " + t(z.shkiah), y, u * 6.2f, Color.WHITE, Typeface.DEFAULT_BOLD)
                y += u * 9f
                text("MAARIV", y, u * 3.2f, soft)
                y += u * 7f
                text("from " + t(z.tzeit), y, u * 6.2f, Color.WHITE, Typeface.DEFAULT_BOLD)
            } else {
                y += u * 9f
                text("Open Torah Daily to load times", y, u * 4f, Color.WHITE)
            }
        }
        val loc = Store.location(c)
        if (loc.isNotEmpty()) {
            y += u * 6f
            text(loc, y, u * 3f, soft)
        }

        // quote of the week, wrapped
        val q = Store.quote(c, p.candles)
        if (q.isNotEmpty()) {
            val tp = TextPaint(Paint.ANTI_ALIAS_FLAG)
            tp.color = Color.parseColor("#E8E2CC")
            tp.textSize = u * 3.6f
            tp.typeface = Typeface.create(Typeface.SERIF, Typeface.ITALIC)
            val width = (w * 0.8f).toInt()
            @Suppress("DEPRECATION")
            val layout = StaticLayout(q, tp, width, Layout.Alignment.ALIGN_CENTER, 1.2f, 0f, false)
            cv.save()
            cv.translate(w * 0.1f, y + u * 7f)
            layout.draw(cv)
            cv.restore()
        }
        return bmp
    }

    private fun maybeNotify(c: Context, p: Period) {
        val now = System.currentTimeMillis()
        if (now >= p.candles) return
        val cal = Calendar.getInstance()
        cal.timeInMillis = p.candles
        val sameDay = Calendar.getInstance().get(Calendar.DAY_OF_YEAR) == cal.get(Calendar.DAY_OF_YEAR)
        val hourNow = Calendar.getInstance().get(Calendar.HOUR_OF_DAY)
        if (!sameDay || hourNow < 8) return

        val prefs = Store.prefs(c)
        val key = p.candles.toString()
        if (prefs.getString("notified", "") == key) return

        val nm = c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= 26) {
            nm.createNotificationChannel(
                NotificationChannel(CHANNEL, "Candle lighting reminder", NotificationManager.IMPORTANCE_HIGH))
        }
        val launch = c.packageManager.getLaunchIntentForPackage(c.packageName)
        val flags = if (Build.VERSION.SDK_INT >= 23)
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        else PendingIntent.FLAG_UPDATE_CURRENT
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(c, CHANNEL)
        else Notification.Builder(c)
        builder.setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("Candle lighting today " + Store.time(p.candles))
            .setContentText(p.title + " · Shabbat ends " + Store.dayTime(p.havdalah))
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
        if (launch != null) builder.setContentIntent(PendingIntent.getActivity(c, 1, launch, flags))
        try {
            nm.notify(1001, builder.build())
            prefs.edit().putString("notified", key).apply()
        } catch (e: SecurityException) {
            // notification permission not granted
        }
    }
}
