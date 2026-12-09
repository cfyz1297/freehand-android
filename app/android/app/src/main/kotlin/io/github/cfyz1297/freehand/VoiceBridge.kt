package io.github.cfyz1297.freehand

import android.content.Context
import android.speech.tts.TextToSpeech
import java.util.Locale

/** Minimal on-device read-aloud bridge; no network and no extra plugin. */
class VoiceBridge(context: Context) {
    private var tts: TextToSpeech? = null
    private var ready = false

    init {
        tts = TextToSpeech(context.applicationContext) { status ->
            ready = status == TextToSpeech.SUCCESS
            if (ready) {
                runCatching { tts?.language = Locale.getDefault() }
            }
        }
    }

    fun speak(text: String) {
        val clean = text.trim().take(6000)
        if (clean.isEmpty()) return
        tts?.stop()
        tts?.speak(clean, TextToSpeech.QUEUE_FLUSH, null, "freehand")
    }

    fun stop() {
        tts?.stop()
    }

    fun shutdown() {
        tts?.stop()
        tts?.shutdown()
        tts = null
        ready = false
    }
}
