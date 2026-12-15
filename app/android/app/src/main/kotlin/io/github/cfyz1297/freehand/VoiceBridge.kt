package io.github.cfyz1297.freehand

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import java.util.Locale

/** Minimal on-device read-aloud bridge; no network and no extra plugin. */
class VoiceBridge(context: Context) {
    private var tts: TextToSpeech? = null
    @Volatile
    private var ready = false
    @Volatile
    private var initFinished = false
    private val main = Handler(Looper.getMainLooper())
    private val pendingVoices = mutableListOf<(List<Map<String, Any?>>) -> Unit>()

    init {
        tts = TextToSpeech(context.applicationContext) { status ->
            ready = status == TextToSpeech.SUCCESS
            if (ready) {
                runCatching { tts?.language = Locale.getDefault() }
            }
            main.post {
                initFinished = true
                val callbacks = pendingVoices.toList()
                pendingVoices.clear()
                for (callback in callbacks) callback(if (ready) voiceList() else emptyList())
            }
        }
    }

    fun voices(done: (List<Map<String, Any?>>) -> Unit) {
        if (tts == null || initFinished) {
            done(if (ready) voiceList() else emptyList())
            return
        }
        if (!ready) {
            pendingVoices.add(done)
            return
        }
        done(voiceList())
    }

    private fun voiceList(): List<Map<String, Any?>> {
        val engine = tts ?: return emptyList()
        val voices = runCatching { engine.voices }.getOrNull().orEmpty()
        return voices.mapNotNull { voice ->
            val locale = voice.locale ?: return@mapNotNull null
            mapOf(
                "name" to voice.name,
                "locale" to locale.toLanguageTag(),
                "local" to !voice.isNetworkConnectionRequired,
            )
        }.sortedWith(compareBy({ (it["local"] as? Boolean) != true }, { it["locale"] as? String ?: "" }, { it["name"] as? String ?: "" }))
    }

    fun speak(text: String, languageTag: String = "", voiceName: String = "") {
        val clean = text.trim().take(6000)
        if (clean.isEmpty()) return
        val engine = tts ?: return
        val picked = if (voiceName.isNotBlank()) {
            runCatching { engine.voices?.firstOrNull { it.name == voiceName } }.getOrNull()
        } else {
            null
        }
        if (picked != null) {
            runCatching { engine.voice = picked }
        } else if (languageTag.isNotBlank()) {
            runCatching { engine.language = Locale.forLanguageTag(languageTag) }
        }
        engine.stop()
        engine.speak(clean, TextToSpeech.QUEUE_FLUSH, null, "freehand")
    }

    fun stop() {
        tts?.stop()
    }

    fun shutdown() {
        val callbacks = pendingVoices.toList()
        pendingVoices.clear()
        for (callback in callbacks) callback(emptyList())
        tts?.stop()
        tts?.shutdown()
        tts = null
        ready = false
        initFinished = true
    }
}
