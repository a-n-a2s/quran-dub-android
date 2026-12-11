package com.ayahstudio.app

import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.StatFs
import android.os.SystemClock
import android.util.Log
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import androidx.media3.common.Effect
import androidx.media3.common.MediaItem
import androidx.media3.common.MimeTypes
import androidx.media3.common.audio.AudioProcessor
import androidx.media3.common.audio.ChannelMixingAudioProcessor
import androidx.media3.common.audio.ChannelMixingMatrix
import androidx.media3.common.audio.SonicAudioProcessor
import androidx.media3.common.util.UnstableApi
import androidx.media3.effect.OverlayEffect
import androidx.media3.effect.Presentation
import androidx.media3.effect.RgbAdjustment
import androidx.media3.effect.TextureOverlay
import androidx.media3.transformer.AudioEncoderSettings
import androidx.media3.transformer.Composition
import androidx.media3.transformer.DefaultEncoderFactory
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.EditedMediaItemSequence
import androidx.media3.transformer.Effects
import androidx.media3.transformer.ExportException
import androidx.media3.transformer.ExportResult
import androidx.media3.transformer.ProgressHolder
import androidx.media3.transformer.Transformer
import androidx.media3.transformer.VideoEncoderSettings
import com.google.common.collect.ImmutableList
import java.io.File
import kotlin.math.abs
import java.util.concurrent.Executors

/**
 * خدمة التصدير بالخلفية (يوم 8، المواصفات القسم 6): Media3 Transformer بيرمّز
 * الفيديو (H.264 + AAC بـ MP4) بنفس أبعاد المقطع، وفوقه صور النص اللي رسمها
 * Flutter ([AyahCueOverlay]). Foreground service عشان يكمّل لو المستخدم طلع من
 * التطبيق، مع إشعار تقدّم (فيه "إلغاء") وإشعار "خلص" (فتح/مشاركة).
 *
 * نوع الخدمة: `mediaProcessing` على أندرويد 15+ (النوع المخصّص لترميز
 * الوسائط)، و`dataSync` على أندرويد 14 (mediaProcessing مش موجود هناك)، وبدون
 * نوع على الأقدم. الاثنين إلهم حد 6 ساعات باليوم على أندرويد 15 ([onTimeout]).
 */
@androidx.annotation.OptIn(markerClass = [UnstableApi::class])
class ExportService : Service() {
    companion object {
        const val ACTION_START = "com.ayahstudio.app.export.START"
        const val ACTION_CANCEL = "com.ayahstudio.app.export.CANCEL"
        const val EXTRA_PLAN = "plan"
        private const val TAG = "AyahExport"

        fun start(ctx: Context, planPath: String) {
            val i = Intent(ctx, ExportService::class.java)
                .setAction(ACTION_START)
                .putExtra(EXTRA_PLAN, planPath)
            ContextCompat.startForegroundService(ctx, i)
        }

        fun cancel(ctx: Context) {
            if (!ExportHub.isRunning) return
            ctx.startService(Intent(ctx, ExportService::class.java).setAction(ACTION_CANCEL))
        }

        /** Uri للمشاركة/الفتح: المعرض لو انحفظ، وإلا FileProvider للملف. */
        fun shareableUri(ctx: Context, status: Map<String, Any?>): Uri? {
            (status["contentUri"] as? String)?.let { return Uri.parse(it) }
            val path = status["outputPath"] as? String ?: return null
            val f = File(path)
            if (!f.exists()) return null
            return FileProvider.getUriForFile(ctx, "${ctx.packageName}.fileprovider", f)
        }
    }

    private val main = Handler(Looper.getMainLooper())
    private val io = Executors.newSingleThreadExecutor()
    private val progressHolder = ProgressHolder()
    private var transformer: Transformer? = null
    private var plan: ExportPlan? = null
    private var overlay: AyahCueOverlay? = null
    private var startedAt = 0L
    private var lastPercent = -1
    private var keepWorkFiles = false
    /** رقم التصدير من مجلد الخطة (…/export/<id>/plan.json) عشان الفشل المبكر يوصل للواجهة. */
    private var reqId: String? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_START -> {
                val path = intent.getStringExtra(EXTRA_PLAN)
                reqId = path?.let { File(it).parentFile?.name }
                val fgError = goForeground(UiText.t("preparing", "جارٍ التجهيز…"), 0, true)
                if (fgError != null) {
                    Log.e(TAG, "startForeground failed: $fgError")
                    fail("foreground", fgError)
                    return START_NOT_STICKY
                }
                if (transformer != null) {
                    // تصدير شغّال: الواجهة بتمنع هالحالة، بس للاحتياط.
                    Log.w(TAG, "export already running, ignoring new request")
                    return START_NOT_STICKY
                }
                if (path == null) {
                    fail("unknown", "لا توجد خطة تصدير")
                } else {
                    begin(path)
                }
            }
            ACTION_CANCEL -> cancelExport()
            else -> if (transformer == null) stopSelf()
        }
        // ما بنرجع لحالنا لو النظام قتل العملية: الخطة والصور بتكون راحت.
        return START_NOT_STICKY
    }

    /**
     * بيحاول startForeground بأنواع مختلفة (بعض الجوالات/النسخ بترفض نوع وبتقبل
     * غيره). بيرجع null لو نجح، وإلا نص كل الأخطاء (استثناء Java مش لازم يوقّع
     * التطبيق: كان هاد سبب الانهيار على جوال أنس).
     */
    private fun goForeground(text: String, percent: Int, indeterminate: Boolean): String? {
        val errors = StringBuilder()
        val n = try {
            ExportNotifications.ensureChannels(this)
            ExportNotifications.progress(this, plan?.title ?: "", percent, indeterminate, text)
        } catch (e: Throwable) {
            return "notification: $e"
        }
        val types = when {
            Build.VERSION.SDK_INT >= 35 -> listOf(
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROCESSING,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC,
                -1,
            )
            Build.VERSION.SDK_INT >= 34 -> listOf(ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC, -1)
            else -> listOf(0)
        }
        for (type in types) {
            try {
                if (type == -1) startForeground(ExportNotifications.ID_PROGRESS, n)
                else ServiceCompat.startForeground(this, ExportNotifications.ID_PROGRESS, n, type)
                return null
            } catch (e: Throwable) {
                errors.append("type=$type: $e\n")
            }
        }
        return errors.toString().trim()
    }

    private fun updateNotification(text: String, percent: Int, indeterminate: Boolean) {
        val n = ExportNotifications.progress(this, plan?.title ?: "", percent, indeterminate, text)
        androidx.core.app.NotificationManagerCompat.from(this).let {
            if (it.areNotificationsEnabled()) {
                @Suppress("MissingPermission")
                it.notify(ExportNotifications.ID_PROGRESS, n)
            }
        }
    }

    private fun status(phase: String, fraction: Double = 0.0, extra: Map<String, Any?> = emptyMap()) {
        ExportHub.update(mapOf("id" to (plan?.id ?: reqId), "phase" to phase, "fraction" to fraction) + extra)
    }

    private fun begin(planPath: String) {
        val p = try {
            ExportPlan.read(planPath)
        } catch (e: Exception) {
            fail("unknown", "تعذّرت قراءة خطة التصدير: ${e.message}")
            return
        }
        plan = p
        keepWorkFiles = try {
            org.json.JSONObject(File(planPath).readText()).optBoolean("keepWorkFiles", false)
        } catch (_: Exception) { false }
        ExportNotifications.cancelDone(this)

        if (!File(p.input).exists() || ((p.audioKind == "external" || p.audioKind == "mix") && !File(p.audioPath ?: "").exists())) {
            fail("inputMissing", "input=${p.input} audio=${p.audioPath}")
            return
        }
        for (c in p.cues) {
            if (!File(c.png).exists()) {
                fail("overlay", "صورة ناقصة: ${c.png}")
                return
            }
        }
        // مساحة: الملف المؤقت + نسخة المعرض + هامش.
        val outFile = File(p.output)
        outFile.parentFile?.mkdirs()
        val free = try { StatFs(outFile.parentFile!!.absolutePath).availableBytes } catch (_: Exception) { Long.MAX_VALUE }
        val needed = p.estimatedBytes * 2 + 50L * 1024 * 1024
        if (free < needed) {
            fail("noSpace", "free=$free needed=$needed")
            return
        }
        outFile.delete()

        try {
            val ov = AyahCueOverlay(p)
            overlay = ov
            val composition = buildComposition(p, ov)
            val encoderFactory = DefaultEncoderFactory.Builder(this)
                .setRequestedVideoEncoderSettings(
                    VideoEncoderSettings.Builder().setBitrate(p.videoBitrate).build()
                )
                .setRequestedAudioEncoderSettings(
                    AudioEncoderSettings.Builder().setBitrate(p.audioBitrate).build()
                )
                .setEnableFallback(true)
                .build()
            val t = Transformer.Builder(this)
                .setVideoMimeType(MimeTypes.VIDEO_H264)
                .setAudioMimeType(MimeTypes.AUDIO_AAC)
                .setEncoderFactory(encoderFactory)
                .addListener(listener)
                .build()
            transformer = t
            startedAt = SystemClock.elapsedRealtime()
            lastPercent = -1
            status("encoding", 0.0)
            t.start(composition, p.output)
            main.post(pollProgress)
        } catch (e: Throwable) {
            Log.e(TAG, "start failed", e)
            transformer = null
            fail("unknown", e.toString())
        }
    }

    /**
     * الفيديو بأبعاد الناتج (زوجية؛ `SCALE_TO_FIT_WITH_CROP` = بدون تمطيط،
     * لو ضلع فردي بينقص بكسل) + طبقة النص. Media3 بيلف الإطارات حسب دوران
     * الملف قبل الـ effects، فالنص دايماً على الفيديو المستقيم زي المعاينة.
     *
     * الصوت (يوم 11: هون بس):
     * - original: صوت الفيديو (كسب 1 = بينسخ بدون إعادة ترميز، وإلا بكسب [ExportPlan.videoGain]).
     * - external: صوت الفيديو مكتوم، وملف التلاوة (بكسبه) مقصوص على نافذة القص.
     * - mix: الاثنين مع بعض بخلّاط Media3، كل واحد بكسبه (stereo 48kHz).
     * - none: بدون صوت.
     * والقص (ClippingConfiguration) والتغميق (RgbAdjustment قبل النص) هون كمان.
     */
    private fun buildComposition(p: ExportPlan, ov: AyahCueOverlay): Composition {
        val videoFx = ArrayList<Effect>()
        // يوم 11: تغميق الفيديو **قبل** النص (النص ما بيتغمّق).
        if (p.darken > 0.001f) {
            val k = (1f - p.darken).coerceIn(0.2f, 1f)
            videoFx.add(RgbAdjustment.Builder().setRedScale(k).setGreenScale(k).setBlueScale(k).build())
        }
        videoFx.add(Presentation.createForWidthAndHeight(p.width, p.height, Presentation.LAYOUT_SCALE_TO_FIT_WITH_CROP))
        videoFx.add(OverlayEffect(ImmutableList.of<TextureOverlay>(ov)))

        val mix = p.audioKind == "mix"
        val keepAudio = p.audioKind == "original" || mix
        val videoAudioFx = if (keepAudio && (mix || abs(p.videoGain - 1f) > 0.001f || p.videoKeepUs != null)) {
            audioChain(p.videoGain, normalize = mix, keepUs = p.videoKeepUs)
        } else {
            ImmutableList.of<AudioProcessor>()
        }

        // يوم 11: القص (الإطارات والصوت). الـ cues محسوبة على خط الناتج.
        val clip = MediaItem.ClippingConfiguration.Builder().setStartPositionMs(p.trimStartMs)
        if (p.trimEndMs >= 0) clip.setEndPositionMs(p.trimEndMs)
        val videoItem = MediaItem.Builder()
            .setUri(Uri.fromFile(File(p.input)))
            .apply { if (p.isTrimmed) setClippingConfiguration(clip.build()) }
            .build()
        val video = EditedMediaItem.Builder(videoItem)
            .setEffects(Effects(videoAudioFx, ImmutableList.copyOf(videoFx)))
            .setRemoveAudio(!keepAudio)
            .build()
        val videoSeq = if (keepAudio) {
            EditedMediaItemSequence.withAudioAndVideoFrom(listOf(video))
        } else {
            EditedMediaItemSequence.withVideoFrom(listOf(video))
        }
        // فيديو HDR (كاميرات كثير جوالات): بنحوّله لـ SDR بالـ GPU، لأنه H.264
        // العادي SDR، وصور النص SDR، والمشاركة (واتساب...) بتتوقع SDR.
        val hdr = Composition.HDR_MODE_TONE_MAP_HDR_TO_SDR_USING_OPEN_GL
        if (p.audioKind != "external" && !mix) return Composition.Builder(videoSeq).setHdrMode(hdr).build()

        // ملف التلاوة: نافذة القص نفسها (توقيته = توقيت الفيديو، لأنه هو اللي
        // انحلّل)، ومقصوص على مدة الناتج. يوم 14: منزاحة بإزاحة شريط التلاوة:
        // نافذة الملف = نافذة القص − الإزاحة، وما يقع قبل أول الملف يصير صمتًا
        // في أول الناتج (LeadingSilenceAudioProcessor).
        val aEnd = when {
            p.trimEndMs >= 0 -> p.trimEndMs
            p.durationMs > 0 -> p.trimStartMs + p.durationMs
            else -> -1L
        }
        val fileStartMs = p.trimStartMs - p.externalOffsetMs
        val leadUs = if (fileStartMs < 0) -fileStartMs * 1000L else 0L
        val aClip = MediaItem.ClippingConfiguration.Builder().setStartPositionMs(maxOf(0L, fileStartMs))
        if (aEnd > 0) aClip.setEndPositionMs(maxOf(1L, aEnd - p.externalOffsetMs))
        val audioItem = MediaItem.Builder()
            .setUri(Uri.fromFile(File(p.audioPath!!)))
            .setClippingConfiguration(aClip.build())
            .build()
        val extFx = if (mix || abs(p.externalGain - 1f) > 0.001f || p.externalKeepUs != null || leadUs > 0) {
            audioChain(p.externalGain, normalize = mix, keepUs = p.externalKeepUs, leadUs = leadUs)
        } else {
            ImmutableList.of<AudioProcessor>()
        }
        val audio = EditedMediaItem.Builder(audioItem)
            .setRemoveVideo(true)
            .setEffects(Effects(extFx, ImmutableList.of<Effect>()))
            .build()
        return Composition.Builder(videoSeq, EditedMediaItemSequence.withAudioFrom(listOf(audio)))
            .setHdrMode(hdr)
            .build()
    }

    /**
     * يوم 11: كسب الصوت (ChannelMixingAudioProcessor بمصفوفة مضروبة بالكسب).
     * للدمج ([normalize]): كل مصدر بيتحوّل لـ stereo و48kHz قبل الخلّاط، عشان
     * اختلاف الـ sample rate والقنوات بين الفيديو وملف التلاوة ما يفرق.
     */
    private fun audioChain(
        gain: Float,
        normalize: Boolean,
        keepUs: List<LongArray>? = null,
        leadUs: Long = 0L,
    ): ImmutableList<AudioProcessor> {
        val mixer = ChannelMixingAudioProcessor()
        for (inCh in 1..2) {
            val outCh = if (normalize) 2 else inCh
            mixer.putChannelMixingMatrix(ChannelMixingMatrix.create(inCh, outCh).scaleBy(gain))
        }
        // يوم 13: الأجزاء المحذوفة من مسار الصوت = صمت (أول المعالجة، بتوقيت خط الناتج).
        // يوم 14: الصمت الأول قبل الغلاف، فعدّاد الغلاف يبقى على خط الناتج.
        val head = buildList<AudioProcessor> {
            if (leadUs > 0) add(LeadingSilenceAudioProcessor(leadUs))
            if (keepUs != null) add(GainEnvelopeAudioProcessor(keepUs))
        }
        if (!normalize) return ImmutableList.copyOf(head + mixer)
        val sonic = SonicAudioProcessor()
        sonic.setOutputSampleRateHz(48000)
        return ImmutableList.copyOf(head + listOf(mixer, sonic))
    }

    private val pollProgress = object : Runnable {
        override fun run() {
            val t = transformer ?: return
            val state = t.getProgress(progressHolder)
            if (state == Transformer.PROGRESS_STATE_AVAILABLE) {
                val pct = progressHolder.progress
                if (pct != lastPercent) {
                    lastPercent = pct
                    status("encoding", pct / 100.0)
                    updateNotification(UiText.t("percent", "{t}٪", "$pct"), pct, false)
                }
            } else if (state == Transformer.PROGRESS_STATE_UNAVAILABLE && lastPercent < 0) {
                lastPercent = 0
                updateNotification(UiText.t("exporting", "جارٍ التصدير…"), 0, true)
            }
            main.postDelayed(this, 500)
        }
    }

    private val listener = object : Transformer.Listener {
        override fun onCompleted(composition: Composition, exportResult: ExportResult) {
            main.removeCallbacks(pollProgress)
            transformer = null
            onEncoded(exportResult)
        }

        override fun onError(composition: Composition, exportResult: ExportResult, exportException: ExportException) {
            main.removeCallbacks(pollProgress)
            transformer = null
            Log.e(TAG, "export failed", exportException)
            val p = plan
            val lowSpace = p != null && try {
                StatFs(File(p.output).parentFile!!.absolutePath).availableBytes < 20L * 1024 * 1024
            } catch (_: Exception) { false }
            val kind = when {
                lowSpace -> "noSpace"
                else -> when (exportException.errorCode) {
                    ExportException.ERROR_CODE_ENCODER_INIT_FAILED,
                    ExportException.ERROR_CODE_ENCODING_FORMAT_UNSUPPORTED,
                    ExportException.ERROR_CODE_ENCODING_FAILED -> "encoderUnsupported"
                    ExportException.ERROR_CODE_DECODER_INIT_FAILED,
                    ExportException.ERROR_CODE_DECODING_FORMAT_UNSUPPORTED,
                    ExportException.ERROR_CODE_DECODING_FAILED -> "decoderUnsupported"
                    ExportException.ERROR_CODE_IO_FILE_NOT_FOUND -> "inputMissing"
                    ExportException.ERROR_CODE_VIDEO_FRAME_PROCESSING_FAILED -> "overlay"
                    in 2000..2999, ExportException.ERROR_CODE_MUXING_FAILED -> "io"
                    else -> "unknown"
                }
            }
            p?.let { File(it.output).delete() }
            fail(kind, "${exportException.errorCodeName}: ${exportException.message}")
        }
    }

    private fun onEncoded(r: ExportResult) {
        val p = plan ?: return
        val out = File(p.output)
        val base = mapOf(
            "outputPath" to out.absolutePath,
            "width" to r.width,
            "height" to r.height,
            "fileSizeBytes" to out.length(),
            "durationMs" to r.approximateDurationMs,
            "elapsedMs" to (SystemClock.elapsedRealtime() - startedAt),
            "videoEncoder" to r.videoEncoderName,
            "averageVideoBitrate" to r.averageVideoBitrate,
            "overlayImagesLoaded" to (overlay?.loadedCount ?: 0),
        )
        status("saving", 0.0, base)
        updateNotification(UiText.t("saving", "الحفظ في المعرض…"), 100, true)
        io.execute {
            var extra: Map<String, Any?> = mapOf("savedToGallery" to false)
            var uri: Uri? = null
            if (GallerySaver.canSave(this)) {
                try {
                    val saved = GallerySaver.save(this, out, p.fileName) { f ->
                        status("saving", f.toDouble(), base)
                    }
                    uri = saved.uri
                    extra = mapOf(
                        "savedToGallery" to true,
                        "contentUri" to saved.uri.toString(),
                        "galleryPath" to saved.displayPath,
                    )
                } catch (e: Exception) {
                    Log.e(TAG, "gallery save failed", e)
                    extra = mapOf("savedToGallery" to false, "saveError" to e.toString())
                }
            }
            val saved = extra["savedToGallery"] == true
            if (saved && !keepWorkFiles) out.delete()
            cleanupWork(p)
            main.post {
                val final = base + extra + mapOf("outputPath" to (if (out.exists()) out.absolutePath else null))
                ExportHub.update(mapOf("id" to p.id, "phase" to "done", "fraction" to 1.0) + final)
                val shareUri = uri ?: shareableUri(this, final)
                finishForeground()
                if (shareUri != null) ExportNotifications.done(this, p.title, shareUri, saved)
                stopSelf()
            }
        }
    }

    private fun cancelExport() {
        val t = transformer
        main.removeCallbacks(pollProgress)
        if (t != null) {
            try { t.cancel() } catch (e: Exception) { Log.w(TAG, "cancel", e) }
        }
        transformer = null
        plan?.let {
            File(it.output).delete()
            cleanupWork(it)
        }
        ExportHub.update(mapOf("id" to plan?.id, "phase" to "cancelled", "fraction" to 0.0))
        finishForeground()
        stopSelf()
    }

    private fun fail(kind: String, detail: String) {
        Log.e(TAG, "fail $kind: $detail")
        ExportHub.update(
            mapOf("id" to (plan?.id ?: reqId), "phase" to "failed", "error" to kind, "errorDetail" to detail, "fraction" to 0.0)
        )
        plan?.let { cleanupWork(it) }
        finishForeground()
        ExportNotifications.failed(this, plan?.title ?: "", errorMessage(kind))
        stopSelf()
    }

    private fun errorMessage(kind: String) = when (kind) {
        "noSpace" -> UiText.t("err.noSpace", "المساحة على الجهاز لا تكفي.")
        "encoderUnsupported" -> UiText.t("err.encoder", "الجهاز لا يدعم ترميز فيديو بهذه الأبعاد.")
        "decoderUnsupported" -> UiText.t("err.decoder", "تعذّرت قراءة صيغة الفيديو الأصلي.")
        "inputMissing" -> UiText.t("err.input", "ملف الفيديو الأصلي غير موجود.")
        "timeout" -> UiText.t("err.timeout", "أوقف نظام أندرويد التصدير لأنه استغرق وقتًا طويلًا في الخلفية.")
        "foreground" -> UiText.t("err.foreground", "رفض نظام أندرويد تشغيل خدمة التصدير. افتح التطبيق وانسخ تقرير التصدير.")
        else -> UiText.t("err.unknown", "حدث خطأ في التصدير. افتح التطبيق لمعرفة التفاصيل.")
    }

    /** صور النص وملف الخطة (بمجلد التصدير) ما عاد إلهم لزوم. */
    private fun cleanupWork(p: ExportPlan) {
        if (keepWorkFiles) return
        try {
            for (c in p.cues) File(c.png).delete()
            p.cues.firstOrNull()?.let { File(it.png).parentFile?.delete() }
        } catch (_: Exception) {}
    }

    private fun finishForeground() {
        ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
    }

    /** أندرويد 15: الخدمة وصلت حد الوقت (6 ساعات باليوم) → لازم نوقف فوراً. */
    override fun onTimeout(startId: Int, fgsType: Int) {
        val t = transformer
        main.removeCallbacks(pollProgress)
        try { t?.cancel() } catch (_: Exception) {}
        transformer = null
        plan?.let { File(it.output).delete() }
        fail("timeout", "fgs timeout type=$fgsType")
    }

    override fun onDestroy() {
        main.removeCallbacks(pollProgress)
        transformer?.let {
            try { it.cancel() } catch (_: Exception) {}
            transformer = null
            ExportHub.update(mapOf("id" to plan?.id, "phase" to "cancelled", "fraction" to 0.0))
        }
        io.shutdown()
        super.onDestroy()
    }
}

