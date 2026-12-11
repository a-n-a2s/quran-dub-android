package com.ayahstudio.app

import androidx.media3.common.C
import androidx.media3.common.audio.AudioProcessor
import androidx.media3.common.audio.BaseAudioProcessor
import androidx.media3.common.util.UnstableApi
import java.nio.ByteBuffer

/**
 * يوم 14 (إزاحة شريط التلاوة): يضع [silenceUs] من الصمت قبل أول الصوت،
 * فيبدأ ملف التلاوة متأخرًا في الناتج بقدر الإزاحة، كما في المعاينة.
 */
@UnstableApi
class LeadingSilenceAudioProcessor(private val silenceUs: Long) : BaseAudioProcessor() {
    private var bytesPerFrame = 0
    private var pendingFrames = 0L
    private var totalFrames = 0L

    override fun onConfigure(inputAudioFormat: AudioProcessor.AudioFormat): AudioProcessor.AudioFormat {
        if (inputAudioFormat.encoding != C.ENCODING_PCM_16BIT) {
            throw AudioProcessor.UnhandledAudioFormatException(inputAudioFormat)
        }
        bytesPerFrame = 2 * inputAudioFormat.channelCount
        totalFrames = silenceUs * inputAudioFormat.sampleRate / 1_000_000L
        pendingFrames = totalFrames
        return inputAudioFormat
    }

    override fun onFlush() {
        pendingFrames = totalFrames
    }

    override fun queueInput(inputBuffer: ByteBuffer) {
        val bytes = inputBuffer.remaining()
        if (bytes == 0) return
        // الصمت على دفعات (≤ 1s من الإطارات) حتى لا نحجز مخزنًا كبيرًا مرة واحدة.
        val lead = if (pendingFrames > 0) minOf(pendingFrames, 48_000L).toInt() else 0
        val leadBytes = lead * bytesPerFrame
        val out = replaceOutputBuffer(if (lead > 0) leadBytes else bytes)
        if (lead > 0) {
            val zero: Byte = 0
            for (i in 0 until leadBytes) out.put(zero)
            pendingFrames -= lead
            // المدخل لم يُستهلك: يعود في النداء التالي بعد إخراج هذا الجزء.
        } else {
            out.put(inputBuffer)
        }
        out.flip()
    }
}
