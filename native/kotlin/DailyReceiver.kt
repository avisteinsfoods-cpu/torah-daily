package com.avi.torah_daily

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Runs on the hourly alarm and after the phone restarts. */
class DailyReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val c = context.applicationContext
        if (intent.action == Intent.ACTION_BOOT_COMPLETED) Lock.schedule(c)
        ShabbatWidget.refreshAll(c)
        Lock.maybeRun(c, false)
    }
}
