package io.github.cfyz1297.freehand

import android.graphics.Color
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val METHODS = "io.github.cfyz1297.freehand/runtime"
        private const val EVENTS = "io.github.cfyz1297.freehand/runtime/events"
        private const val VOICE = "io.github.cfyz1297.freehand/voice"
        private const val SPEECH = "io.github.cfyz1297.freehand/speech"
        private const val SPEECH_EVENTS = "io.github.cfyz1297.freehand/speech/events"
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.statusBarColor = Color.TRANSPARENT
        window.navigationBarColor = Color.TRANSPARENT
    }

    private lateinit var voice: VoiceBridge
    private lateinit var vault: TokenVault
    private lateinit var speech: SpeechBridge

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val controller = RuntimeController.get(applicationContext)
        voice = VoiceBridge(applicationContext)
        vault = TokenVault(applicationContext)
        speech = SpeechBridge(this)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHODS).setMethodCallHandler { call, result ->
            when (call.method) {
                "status" -> result.success(controller.statusMap())
                "install" -> controller.installAsync { result.success(it) }
                "start" -> controller.startAsync { result.success(it) }
                "stop" -> controller.stopAsync { result.success(it) }
                "restart" -> controller.restartAsync { result.success(it) }
                "reset" -> controller.resetAsync(call.argument<Boolean>("deleteData") == true) { result.success(it) }
                "logs" -> result.success(controller.logs())
                "setPhoneStorage" -> {
                    controller.setPhoneStorage(call.argument<Boolean>("enabled") == true)
                    result.success(controller.phoneStorage())
                }
                "openLogs" -> result.success(true)
                "saveToken" -> result.success(vault.save(call.argument<String>("token") ?: ""))
                "loadToken" -> result.success(vault.load())
                "clearToken" -> {
                    vault.clear()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, VOICE).setMethodCallHandler { call, result ->
            when (call.method) {
                "speak" -> {
                    voice.speak(
                        call.argument<String>("text") ?: "",
                        call.argument<String>("locale") ?: "",
                        call.argument<String>("voice") ?: "",
                    )
                    result.success(true)
                }
                "voices" -> voice.voices { result.success(it) }
                "stop" -> {
                    voice.stop()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SPEECH).setMethodCallHandler(speech)
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, SPEECH_EVENTS).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    speech.setSink { event -> events.success(event) }
                }

                override fun onCancel(arguments: Any?) {
                    speech.setSink(null)
                }
            },
        )
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENTS).setStreamHandler(
            object : EventChannel.StreamHandler {
                private var sink: RuntimeController.Sink? = null

                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    val s = RuntimeController.Sink { event -> events.success(event) }
                    sink = s
                    controller.addSink(s)
                }

                override fun onCancel(arguments: Any?) {
                    sink?.let(controller::removeSink)
                    sink = null
                }
            },
        )
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (::speech.isInitialized) speech.onRequestPermissionsResult(requestCode, grantResults)
    }

    override fun onDestroy() {
        if (::voice.isInitialized) voice.shutdown()
        if (::speech.isInitialized) speech.destroy()
        super.onDestroy()
    }
}
