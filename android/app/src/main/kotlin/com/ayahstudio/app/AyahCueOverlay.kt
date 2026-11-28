package com.ayahstudio.app

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import androidx.media3.common.OverlaySettings
import androidx.media3.common.VideoFrameProcessingException
import androidx.media3.common.util.UnstableApi
import androidx.media3.effect.BitmapOverlay
import androidx.media3.effect.StaticOverlaySettings

/**
 * طبقة النص فوق إطارات الفيديو (يوم 8) لـ Media3 `OverlayEffect`.
 *
 * - بأي لحظة في مقطع واحد ظاهر بالأكثر (النوافذ ما بتتداخل، OverlayTimeline).
 *   صورته (PNG شفافة رسمها Flutter بـ AyahOverlayFrame) بتنقرأ مرة وحدة لما
 *   يبلّش المقطع، وبتضل لحد ما يبلّش اللي بعده.
 * - الصورة بحجمها بالبكسل (Media3 بيحافظ على حجم الـ overlay بالنسبة للإطار)،
 *   ومحطوطة على شريط الكتلة ([ExportPlan.bandTop]) بعرض الإطار كامل.
 * - الشفافية (fade) من [ExportPlan.Cue.alphaAt]، بدون إعادة رسم الصورة لكل إطار.
 */
@androidx.annotation.OptIn(markerClass = [UnstableApi::class])
class AyahCueOverlay(private val plan: ExportPlan) : BitmapOverlay() {
    private val transparent: Bitmap = Bitmap.createBitmap(2, 2, Bitmap.Config.ARGB_8888)
    private var loadedIndex = -1
    private var loadedBitmap: Bitmap? = null

    /** للتقرير بعد التصدير: كم صورة انقرأت فعلاً. */
    @Volatile var loadedCount = 0
        private set

    // NDC (فوق = +1): مركز الشريط عمودياً، وبالنص أفقياً.
    private val bandAnchorY: Float =
        1f - 2f * (plan.bandTop + plan.bandHeight / 2f) / plan.height.toFloat()

    /**
     * يوم 11 (القص): الـ cues على خط الناتج (بيبلّش من 0). لو Media3 بيعطي
     * الإطارات بوقتها بالأصل (بعد بداية القص)، بنطرح بداية القص؛ ولو بيعطيها
     * من 0، ما بنطرح شي. بنقرّر من أول إطار (الفرق ≥ نص بداية القص).
     */
    private var offsetUs: Long = -1L

    private fun rel(tUs: Long): Long {
        if (offsetUs < 0L) {
            val ts = plan.trimStartMs * 1000L
            offsetUs = if (ts > 0L && tUs >= ts / 2) ts else 0L
        }
        return tUs - offsetUs
    }

    private fun cueIndexAt(tUs: Long): Int {
        val cues = plan.cues
        var lo = 0
        var hi = cues.size - 1
        while (lo <= hi) {
            val mid = (lo + hi) ushr 1
            val c = cues[mid]
            when {
                tUs < c.startUs -> hi = mid - 1
                tUs >= c.endUs -> lo = mid + 1
                else -> return mid
            }
        }
        return -1
    }

    @Throws(VideoFrameProcessingException::class)
    override fun getBitmap(presentationTimeUs: Long): Bitmap {
        val i = cueIndexAt(rel(presentationTimeUs))
        if (i < 0) return transparent
        if (i != loadedIndex) {
            val cue = plan.cues[i]
            // يوم 9 (0ب): الـ PNG بألفا "مباشرة" (straight) وشيدر Media3 بيمزج
            // بالألفا مرة تانية، فلو انفكّت الصورة بألفا مضروبة مسبقاً (الافتراضي)
            // بتنضرب الألفا مرتين: الظل الأبيض (لنص أسود) بيضعف جداً (قياس
            // e2e: 38% بس من المعاينة)، والأسود ما بيتأثر (rgb=0). لذلك بنفكها
            // بدون ضرب مسبق.
            val opts = BitmapFactory.Options().apply {
                inPremultiplied = false
                inPreferredConfig = Bitmap.Config.ARGB_8888
            }
            val bmp = BitmapFactory.decodeFile(cue.png, opts)
                ?: throw VideoFrameProcessingException("ما قدرنا نقرأ صورة النص: ${cue.png}")
            loadedBitmap = bmp
            loadedIndex = i
            loadedCount++
        }
        return loadedBitmap!!
    }

    override fun getOverlaySettings(presentationTimeUs: Long): OverlaySettings {
        val t = rel(presentationTimeUs)
        val i = cueIndexAt(t)
        val alpha = if (i < 0) 0f else plan.cues[i].alphaAt(t)
        return StaticOverlaySettings.Builder()
            .setAlphaScale(alpha)
            .setBackgroundFrameAnchor(0f, bandAnchorY)
            .setOverlayFrameAnchor(0f, 0f)
            .build()
    }
}
