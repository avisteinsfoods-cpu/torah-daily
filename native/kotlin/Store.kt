package com.avi.torah_daily

import android.content.Context
import android.content.SharedPreferences
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

data class Period(val title: String, val candles: Long, val havdalah: Long)

data class Zmanim(val netz: Long, val sofTefillah: Long, val minchaGedola: Long, val shkiah: Long, val tzeit: Long)

object Store {
    private const val NAME = "torah_daily_native"

    fun prefs(c: Context): SharedPreferences = c.getSharedPreferences(NAME, Context.MODE_PRIVATE)

    fun save(c: Context, json: String) {
        prefs(c).edit().putString("data", json).apply()
    }

    fun data(c: Context): JSONObject? {
        val raw = prefs(c).getString("data", null) ?: return null
        return try { JSONObject(raw) } catch (e: Exception) { null }
    }

    fun next(c: Context, now: Long = System.currentTimeMillis()): Period? {
        val arr = data(c)?.optJSONArray("periods") ?: return null
        for (i in 0 until arr.length()) {
            val o = arr.getJSONObject(i)
            val h = o.getLong("havdalah")
            if (h > now) return Period(o.optString("title", "Shabbat"), o.getLong("candles"), h)
        }
        return null
    }

    fun quote(c: Context, seed: Long): String {
        val arr = data(c)?.optJSONArray("quotes") ?: return ""
        if (arr.length() == 0) return ""
        val week = (seed / 604800000L).toInt()
        return arr.optString(((week % arr.length()) + arr.length()) % arr.length())
    }

    fun today(): String = SimpleDateFormat("yyyy-MM-dd", Locale.UK).format(Date())

    fun zmanimToday(c: Context): Zmanim? {
        val arr = data(c)?.optJSONArray("days") ?: return null
        val key = today()
        for (i in 0 until arr.length()) {
            val o = arr.getJSONObject(i)
            if (o.optString("date") == key) {
                return Zmanim(o.optLong("netz"), o.optLong("sofTefillah"), o.optLong("minchaGedola"),
                    o.optLong("shkiah"), o.optLong("tzeit"))
            }
        }
        return null
    }

    /** True from the morning of candle lighting day until havdalah. */
    fun isShabbatMode(p: Period, now: Long = System.currentTimeMillis()): Boolean {
        val day = SimpleDateFormat("yyyy-MM-dd", Locale.UK).format(Date(p.candles))
        return (day == today() || now >= p.candles) && now < p.havdalah
    }

    fun location(c: Context): String = data(c)?.optString("location", "") ?: ""

    fun time(ms: Long): String =
        SimpleDateFormat("h:mma", Locale.UK).format(Date(ms)).lowercase(Locale.UK)

    fun dayTime(ms: Long): String =
        SimpleDateFormat("EEE", Locale.UK).format(Date(ms)) + " " + time(ms)

    fun countdown(p: Period, now: Long = System.currentTimeMillis()): String {
        if (now >= p.candles) return "Shabbat Shalom · ends " + time(p.havdalah)
        val mins = (p.candles - now) / 60000L
        val d = mins / 1440
        val h = (mins % 1440) / 60
        val m = mins % 60
        return when {
            d >= 1 -> "Candles in ${d}d ${h}h"
            h >= 1 -> "Candles in ${h}h ${m}m"
            else -> "Candles in ${m}m"
        }
    }
}
