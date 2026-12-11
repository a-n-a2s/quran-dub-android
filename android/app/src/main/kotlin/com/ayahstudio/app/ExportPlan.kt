package com.ayahstudio.app

import org.json.JSONObject
import java.io.File

/**
 * خطة التصدير (يوم 8) زي ما بيكتبها Dart (`lib/export/export_plan.dart`، نفس
 * المفاتيح). الـ Kotlin ما بيرسم ولا بيحسب أي شي من شكل النص: بس بيحط الصور
 * الجاهزة فوق الإطارات بالتوقيت والشفافية اللي بالخطة.
 */
data class ExportPlan(
    val id: String,
    val input: String,
    /** "original" / "external" / "mix" / "none" (يوم 11: الدمج والكسب). */
    val audioKind: String,
    val audioPath: String?,
    val width: Int,
    val height: Int,
    val sourceWidth: Int,
    val sourceHeight: Int,
    val videoBitrate: Int,
    val audioBitrate: Int,
    val fps: Double,
    val durationMs: Long,
    val fileName: String,
    val output: String,
    val estimatedBytes: Long,
    val bandTop: Int,
    val bandHeight: Int,
    val cues: List<Cue>,
    val title: String,
    /** يوم 11: كسب صوت الفيديو وملف التلاوة (original/external/mix). */
    val videoGain: Float = 1f,
    val externalGain: Float = 1f,
    /** يوم 11: القص (ms من أول الأصل). [trimEndMs] < 0 = لآخر المقطع. */
    val trimStartMs: Long = 0L,
    val trimEndMs: Long = -1L,
    /** يوم 11: تغميق الفيديو تحت النص (0..0.6). */
    val darken: Float = 0f,
    /** يوم 13: الأجزاء المسموعة من صوت الفيديو/ملف التلاوة (µs على خط الناتج). null = كله. */
    val videoKeepUs: List<LongArray>? = null,
    val externalKeepUs: List<LongArray>? = null,
    /** يوم 14: إزاحة ملف التلاوة (ms؛ موجب = يبدأ متأخرًا). */
    val externalOffsetMs: Long = 0L,
) {
    val isTrimmed: Boolean get() = trimStartMs > 0L || trimEndMs >= 0L

    /** صورة نص من [startUs] لـ [endUs]، وشفافيتها عينات (وقت، alpha) خطية. */
    class Cue(
        val startUs: Long,
        val endUs: Long,
        val png: String,
        private val keyTimesUs: LongArray,
        private val keyAlphas: FloatArray,
    ) {
        /** الشفافية بلحظة [tUs] (نفس OverlayTimeline.opacityOf بالـ Dart، بعينات). */
        fun alphaAt(tUs: Long): Float {
            val n = keyTimesUs.size
            if (n == 0) return 1f
            if (tUs <= keyTimesUs[0]) return keyAlphas[0]
            if (tUs >= keyTimesUs[n - 1]) return keyAlphas[n - 1]
            var lo = 0
            var hi = n - 1
            while (hi - lo > 1) {
                val mid = (lo + hi) ushr 1
                if (keyTimesUs[mid] <= tUs) lo = mid else hi = mid
            }
            val t0 = keyTimesUs[lo]
            val t1 = keyTimesUs[hi]
            val f = if (t1 > t0) (tUs - t0).toFloat() / (t1 - t0).toFloat() else 0f
            return (keyAlphas[lo] + (keyAlphas[hi] - keyAlphas[lo]) * f).coerceIn(0f, 1f)
        }
    }

    companion object {
        fun read(path: String): ExportPlan = parse(File(path).readText())

        fun parse(json: String): ExportPlan {
            val o = JSONObject(json)
            UiText.load(o.optJSONObject("ui"))
            val audio = o.getJSONObject("audio")
            val band = o.getJSONObject("band")
            val cuesJson = o.getJSONArray("cues")
            val cues = ArrayList<Cue>(cuesJson.length())
            for (i in 0 until cuesJson.length()) {
                val c = cuesJson.getJSONObject(i)
                val keys = c.getJSONArray("alpha")
                val times = LongArray(keys.length())
                val alphas = FloatArray(keys.length())
                for (k in 0 until keys.length()) {
                    val pair = keys.getJSONArray(k)
                    times[k] = (pair.getDouble(0) * 1e6).toLong()
                    alphas[k] = pair.getDouble(1).toFloat()
                }
                cues.add(
                    Cue(
                        startUs = (c.getDouble("start") * 1e6).toLong(),
                        endUs = (c.getDouble("end") * 1e6).toLong(),
                        png = c.getString("png"),
                        keyTimesUs = times,
                        keyAlphas = alphas,
                    )
                )
            }
            cues.sortBy { it.startUs }
            val trim = o.optJSONObject("trim")
            val keep = o.optJSONObject("audioKeep")
            fun keepOf(name: String): List<LongArray>? {
                val arr = keep?.optJSONArray(name) ?: return null
                return (0 until arr.length()).map {
                    val p = arr.getJSONArray(it)
                    longArrayOf(p.getLong(0) * 1000L, p.getLong(1) * 1000L)
                }
            }
            return ExportPlan(
                id = o.getString("id"),
                input = o.getString("input"),
                audioKind = audio.getString("kind"),
                audioPath = if (audio.isNull("path")) null else audio.getString("path"),
                width = o.getInt("width"),
                height = o.getInt("height"),
                sourceWidth = o.optInt("sourceWidth", o.getInt("width")),
                sourceHeight = o.optInt("sourceHeight", o.getInt("height")),
                videoBitrate = o.getInt("videoBitrate"),
                audioBitrate = o.optInt("audioBitrate", 192000),
                fps = o.optDouble("fps", 30.0),
                durationMs = o.optLong("durationMs", 0L),
                fileName = o.getString("fileName"),
                output = o.getString("output"),
                estimatedBytes = o.optLong("estimatedBytes", 0L),
                bandTop = band.getInt("top"),
                bandHeight = band.getInt("height"),
                cues = cues,
                title = o.optString("title", ""),
                videoGain = audio.optDouble("videoGain", if (audio.getString("kind") == "external") 0.0 else 1.0).toFloat(),
                externalGain = audio.optDouble("externalGain", 1.0).toFloat(),
                trimStartMs = trim?.optLong("startMs", 0L) ?: 0L,
                trimEndMs = if (trim == null || trim.isNull("endMs")) -1L else trim.getLong("endMs"),
                darken = o.optDouble("darken", 0.0).toFloat(),
                videoKeepUs = keepOf("video"),
                externalKeepUs = keepOf("external"),
                externalOffsetMs = o.optLong("externalOffsetMs", 0L),
            )
        }
    }
}
