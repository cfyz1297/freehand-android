package io.github.cfyz1297.freehand

import android.Manifest
import android.app.Activity
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Bundle
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.RecognitionService
import android.speech.SpeechRecognizer
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** One-shot system speech recognition for the composer; no audio leaves the device except to the system service. */
class SpeechBridge(private val activity: Activity) : MethodChannel.MethodCallHandler {
    private var recognizer: SpeechRecognizer? = null
    private var pending: MethodChannel.Result? = null
    private var sink: ((Map<String, Any?>) -> Unit)? = null
    private var pendingLocale = ""
    private var pendingOffline = false
    private var pendingService = ""
    private var generation = 0
    private var pendingPermissionCode = 0
    private var nextPermissionCode = REQUEST_MIC

    fun setSink(callback: ((Map<String, Any?>) -> Unit)?) {
        sink = callback
    }

    private fun emit(type: String, text: String) {
        sink?.invoke(mapOf("type" to type, "text" to text))
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isAvailable" -> result.success(SpeechRecognizer.isRecognitionAvailable(activity))
            "listen" -> listen(call, result)
            "services" -> result.success(services())
            "cancel" -> {
                val waiting = pending
                pending = null
                pendingPermissionCode = 0
                waiting?.error("cancelled", "Speech recognition cancelled", null)
                finish()
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    private fun listen(call: MethodCall, result: MethodChannel.Result) {
        val rawLocale = call.argument<String>("locale")?.trim().orEmpty()
        pendingLocale = if (rawLocale.matches(Regex("[A-Za-z0-9-]{2,35}"))) rawLocale else ""
        pendingOffline = call.argument<Boolean>("preferOffline") == true
        val rawService = call.argument<String>("service")?.trim().orEmpty().take(300)
        pendingService = if (
            rawService.isNotEmpty() &&
            ComponentName.unflattenFromString(rawService) != null &&
            services().any { it["id"] == rawService }
        ) rawService else ""
        if (pending != null) {
            result.error("busy", "Already listening", null)
            return
        }
        if (pendingPermissionCode != 0) {
            result.error("busy", "Waiting for microphone permission", null)
            return
        }
        if (!SpeechRecognizer.isRecognitionAvailable(activity)) {
            result.error("unavailable", "Speech recognition is not available", null)
            return
        }
        if (activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            pending = result
            pendingPermissionCode = nextPermissionCode++
            if (nextPermissionCode > 9000) nextPermissionCode = REQUEST_MIC + 1
            activity.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), pendingPermissionCode)
            return
        }
        begin(result)
    }

    fun onRequestPermissionsResult(requestCode: Int, grantResults: IntArray): Boolean {
        if (requestCode != pendingPermissionCode) return false
        pendingPermissionCode = 0
        val result = pending ?: return true
        pending = null
        if (grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED) {
            begin(result)
        } else {
            result.error("permission", "Microphone permission denied", null)
        }
        return true
    }

    private fun begin(result: MethodChannel.Result) {
        pending = result
        val token = ++generation
        val component = pendingService.takeIf { it.isNotEmpty() }?.let { ComponentName.unflattenFromString(it) }
        val speech = component?.let { runCatching { SpeechRecognizer.createSpeechRecognizer(activity, it) }.getOrNull() }
            ?: SpeechRecognizer.createSpeechRecognizer(activity)
        recognizer = speech
        speech.setRecognitionListener(object : RecognitionListener {
            override fun onReadyForSpeech(params: Bundle?) {}
            override fun onBeginningOfSpeech() {}
            override fun onRmsChanged(rmsdB: Float) {}
            override fun onBufferReceived(buffer: ByteArray?) {}
            override fun onEndOfSpeech() {}

            override fun onError(error: Int) {
                if (token != generation) return
                val result = pending ?: return
                pending = null
                result.error("speech", errorMessage(error), error)
                finish()
            }

            override fun onResults(results: Bundle?) {
                if (token != generation) return
                val result = pending ?: return
                pending = null
                val text = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull().orEmpty()
                emit("final", text)
                result.success(text)
                finish()
            }

            override fun onPartialResults(partialResults: Bundle?) {
                if (token != generation) return
                val text = partialResults?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull().orEmpty()
                if (text.isNotEmpty()) emit("partial", text)
            }
            override fun onEvent(eventType: Int, params: Bundle?) {}
        })
        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            val language = pendingLocale.ifBlank { java.util.Locale.getDefault().toLanguageTag() }
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, language)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_PREFERENCE, language)
            putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, pendingOffline)
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
            putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, activity.packageName)
        }
        runCatching { speech.startListening(intent) }
            .onFailure { error ->
                val waiting = pending
                pending = null
                waiting?.error("speech", error.message ?: "Could not start listening", null)
                finish()
            }
    }

    private fun errorMessage(code: Int): String = when (code) {
        SpeechRecognizer.ERROR_AUDIO -> "Audio recording error"
        SpeechRecognizer.ERROR_CLIENT -> "Speech recognizer error"
        SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "Microphone permission denied"
        SpeechRecognizer.ERROR_NETWORK -> "Network error"
        SpeechRecognizer.ERROR_NETWORK_TIMEOUT -> "Network timeout"
        SpeechRecognizer.ERROR_NO_MATCH -> "No speech recognized"
        SpeechRecognizer.ERROR_RECOGNIZER_BUSY -> "Speech recognizer is busy"
        SpeechRecognizer.ERROR_SERVER -> "Speech service error"
        SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> "No speech heard"
        else -> "Speech recognition failed"
    }

    private fun finish() {
        generation++
        val speech = recognizer
        recognizer = null
        if (speech != null) {
            runCatching { speech.stopListening() }
            runCatching { speech.destroy() }
        }
    }

    private fun services(): List<Map<String, Any?>> {
        val pm = activity.packageManager
        return runCatching {
            pm.queryIntentServices(Intent(RecognitionService.SERVICE_INTERFACE), 0).mapNotNull { resolved ->
                val info = resolved.serviceInfo ?: return@mapNotNull null
                val id = ComponentName(info.packageName, info.name).flattenToString()
                val label = runCatching { info.loadLabel(pm).toString() }.getOrDefault(info.name)
                mapOf("id" to id, "label" to label, "package" to info.packageName)
            }.sortedWith(compareBy({ it["label"] as? String ?: "" }, { it["id"] as? String ?: "" }))
        }.getOrDefault(emptyList())
    }

    fun destroy() {
        pending?.error("cancelled", "Speech recognition cancelled", null)
        pending = null
        pendingPermissionCode = 0
        finish()
    }

    companion object {
        private const val REQUEST_MIC = 7741
    }
}
