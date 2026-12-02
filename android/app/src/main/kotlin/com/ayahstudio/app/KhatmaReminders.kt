package com.ayahstudio.app

import android.annotation.SuppressLint
import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import org.json.JSONObject
import java.util.Calendar

/**
 * تذكير الختمة اليومي: إشعار كل يوم في وقت يحدده المستخدم حتى نهاية الختمة.
 * يُجدول بـ AlarmManager (تنبيه غير دقيق يسمح له بالعمل أثناء السكون) بلا أي صلاحية خاصة،
 * وتُحفظ بياناته في SharedPreferences لإعادة الجدولة بعد إعادة تشغيل الجهاز.
 * النصوص (العنوان والمحتوى واسم القناة) تُرسَل من واجهة Flutter بلغة المستخدم وتُحفظ معه،
 * لأن المستقبِل يعمل والتطبيق مغلق.
 */
object KhatmaReminders {
    private const val PREFS = "khatma_reminders"
    private const val CHANNEL = "khatma_reminder"

    private fun prefs(ctx: Context) = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun schedule(
        ctx: Context, id: Int, hour: Int, minute: Int, endMillis: Long,
        title: String, body: String, channelName: String,
    ) {
        val o = JSONObject()
            .put("hour", hour).put("minute", minute).put("end", endMillis)
            .put("title", title).put("body", body).put("channel", channelName)
        prefs(ctx).edit().putString(id.toString(), o.toString()).apply()
        setNext(ctx, id)
    }

    fun cancel(ctx: Context, id: Int) {
        alarmManager(ctx)?.cancel(pending(ctx, id))
        prefs(ctx).edit().remove(id.toString()).apply()
    }

    fun rescheduleAll(ctx: Context) {
        for (key in prefs(ctx).all.keys) key.toIntOrNull()?.let { setNext(ctx, it) }
    }

    /** يجدول التنبيه التالي، أو يلغي الختمة إن تجاوز موعده نهايتها. */
    fun setNext(ctx: Context, id: Int, now: Long = System.currentTimeMillis()) {
        val o = read(ctx, id) ?: return
        val trigger = nextTrigger(o.optInt("hour"), o.optInt("minute"), now)
        if (trigger > o.optLong("end")) {
            cancel(ctx, id)
            return
        }
        val am = alarmManager(ctx) ?: return
        try {
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, trigger, pending(ctx, id))
        } catch (_: Exception) {
        }
    }

    fun nextTrigger(hour: Int, minute: Int, now: Long): Long {
        val c = Calendar.getInstance().apply {
            timeInMillis = now
            set(Calendar.HOUR_OF_DAY, hour)
            set(Calendar.MINUTE, minute)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        if (c.timeInMillis <= now) c.add(Calendar.DAY_OF_YEAR, 1)
        return c.timeInMillis
    }

    private fun read(ctx: Context, id: Int): JSONObject? =
        prefs(ctx).getString(id.toString(), null)?.let {
            try { JSONObject(it) } catch (_: Exception) { null }
        }

    private fun alarmManager(ctx: Context) = ctx.getSystemService(Context.ALARM_SERVICE) as? AlarmManager

    private fun pending(ctx: Context, id: Int): PendingIntent =
        PendingIntent.getBroadcast(
            ctx, id,
            Intent(ctx, KhatmaReminderReceiver::class.java).putExtra("id", id),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )

    @SuppressLint("MissingPermission") // نفحص areNotificationsEnabled قبل الإرسال.
    fun show(ctx: Context, id: Int) {
        val o = read(ctx, id) ?: return
        val nm = NotificationManagerCompat.from(ctx)
        if (!nm.areNotificationsEnabled()) return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            ctx.getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel(CHANNEL, o.optString("channel"), NotificationManager.IMPORTANCE_DEFAULT)
            )
        }
        val launch = ctx.packageManager.getLaunchIntentForPackage(ctx.packageName)
        val open = launch?.let {
            PendingIntent.getActivity(ctx, 5, it, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        }
        val n = NotificationCompat.Builder(ctx, CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_ayah)
            .setContentTitle(o.optString("title"))
            .setContentText(o.optString("body"))
            .setAutoCancel(true)
            .setContentIntent(open)
            .build()
        nm.notify(id, n)
    }
}

/** يعمل وقت التذكير: يعرض الإشعار ثم يجدول تذكير اليوم التالي. */
class KhatmaReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getIntExtra("id", -1)
        if (id < 0) return
        KhatmaReminders.show(context, id)
        KhatmaReminders.setNext(context, id)
    }
}

/** بعد إعادة تشغيل الجهاز: تُمحى التنبيهات المجدولة فنعيدها. */
class KhatmaBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED) KhatmaReminders.rescheduleAll(context)
    }
}
