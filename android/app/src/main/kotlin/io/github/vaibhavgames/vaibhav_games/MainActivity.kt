package io.github.vaibhavgames.vaibhav_games

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val audioExecutor = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "vaibhav_games/audio")
            .setMethodCallHandler { call, result ->
                if (call.method == "playPcm") {
                    val pcm = call.argument<ByteArray>("pcm")
                    val sampleRate = call.argument<Int>("sampleRate") ?: 22050
                    if (pcm != null && pcm.isNotEmpty()) {
                        audioExecutor.execute { playPcm(pcm, sampleRate) }
                    }
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun playPcm(pcm: ByteArray, sampleRate: Int) {
        try {
            val attrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_GAME)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            val format = AudioFormat.Builder()
                .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                .setSampleRate(sampleRate)
                .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                .build()
            val track = AudioTrack(
                attrs,
                format,
                pcm.size,
                AudioTrack.MODE_STATIC,
                android.media.AudioManager.AUDIO_SESSION_ID_GENERATE,
            )
            track.write(pcm, 0, pcm.size)
            track.play()
            val durationMs = ((pcm.size / 2.0) / sampleRate * 1000.0).toLong() + 80L
            Thread.sleep(durationMs.coerceAtMost(1500L))
            track.stop()
            track.release()
        } catch (_: Throwable) {
            // Silently ignore audio device errors so gameplay is never interrupted.
        }
    }

    override fun onDestroy() {
        audioExecutor.shutdownNow()
        super.onDestroy()
    }
}
