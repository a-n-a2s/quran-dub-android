package com.ayahstudio.app

import androidx.media3.common.C
import androidx.media3.common.audio.AudioProcessor
import androidx.media3.common.audio.BaseAudioProcessor
import androidx.media3.common.util.UnstableApi
import java.nio.ByteBuffer
import java.nio.ByteOrder

/**
 * يوم 13 (مسارا الصوت على الخط الزمني): يُبقي الصوت مسموعًا داخل الأجزاء
 * المحفوظة [keepUs] فقط (أزمنة على خط الناتج، من أول المقطع بعد القص)،
 * وصمت خارجها، مع انتقال ناعم 10ms لتجنّب الطقطقة. نفس الأجزاء التي تكتمها
 * المعاينة (`media_tracks.dart`)، فالمسموع في الناتج = المسموع في المعاينة.
 */
@UnstableApi
class GainEnvelopeAudioProcessor(private val keepUs: List<LongArray>) : BaseAudioProcessor() {
    private var sampleRate = 0
    private var channels = 0
    private var frame = 0L
    private var gain = 0f
    private var step = 1f

    override fun onConfigure(inputAudioFormat: AudioProcessor.AudioFormat): AudioProcessor.AudioFormat {
        if (inputAudioFormat.encoding != C.ENCODING_PCM_16BIT) {
            throw AudioProcessor.UnhandledAudioFormatException(inputAudioFormat)
        }
        sampleRate = inputAudioFormat.sampleRate
        channels = inputAudioFormat.channelCount
        frame = 0L
        step = 1f / (0.01f * sampleRate).coerceAtLeast(1f)
        gain = if (inside(0L)) 1f else 0f
        return inputAudioFormat
    }

    private fun inside(tUs: Long): Boolean {
        for (r in keepUs) {
            if (tUs >= r[0] && tUs < r[1]) return true
        }
        return false
    }

    override fun queueInput(inputBuffer: ByteBuffer) {
        val bytes = inputBuffer.remaining()
        if (bytes == 0) return
        val out = replaceOutputBuffer(bytes)
        val inp = inputBuffer.order(ByteOrder.nativeOrder())
        val frames = bytes / (2 * channels)
        for (f in 0 until frames) {
            val tUs = (frame + f) * 1_000_000L / sampleRate
            val target = if (inside(tUs)) 1f else 0f
            gain = if (gain < target) minOf(target, gain + step) else maxOf(target, gain - step)
            for (c in 0 until channels) {
                val s = inp.short
                out.putShort((s * gain).toInt().coerceIn(-32768, 32767).toShort())
            }
        }
        frame += frames
        out.flip()
    }
}
