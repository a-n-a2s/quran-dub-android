package com.ayahstudio.app

import org.json.JSONObject

/**
 * نصوص الإشعارات بلغة واجهة التطبيق (يوم 12): الواجهة (Dart) ترسلها مع خطة
 * التصدير بمفتاح "ui"، لأن لغة التطبيق قد تختلف عن لغة النظام. لو غابت
 * (خطة قديمة أو فشل مبكر قبل قراءة الخطة) نرجع للنص العربي الافتراضي.
 */
object UiText {
    @Volatile
    var strings: Map<String, String> = emptyMap()

    fun t(key: String, fallback: String): String =
        strings[key]?.takeIf { it.isNotEmpty() } ?: fallback

    /** "{t}" → [value]. */
    fun t(key: String, fallback: String, value: String): String = t(key, fallback).replace("{t}", value)

    fun load(o: JSONObject?) {
        if (o == null) return
        val m = HashMap<String, String>()
        val it = o.keys()
        while (it.hasNext()) {
            val k = it.next()
            m[k] = o.optString(k, "")
        }
        strings = m
    }
}
