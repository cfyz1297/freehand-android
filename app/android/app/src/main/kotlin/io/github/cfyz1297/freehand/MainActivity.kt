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
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.statusBarColor = Color.TRANSPARENT
        window.navigationBarColor = Color.TRANSPARENT
    }

    private lateinit var voice: VoiceBridge

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val controller = RuntimeController.get(applicationContext)
        voice = VoiceBridge(applicationContext)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHODS).setMethodCallHandler { call, result ->
            when (call.method) {
                "status" -> result.success(controller.statusMap())
                "install" -> controller.installAsync { result.success(it) }
                "start" -> controller.startAsync { result.success(it) }
                "stop" -> controller.stopAsync { result.success(it) }
                "restart" -> controller.restartAsync { result.success(it) }
                "logs" -> result.success(controller.logs())
                "setPhoneStorage" -> {
                    controller.setPhoneStorage(call.argument<Boolean>("enabled") == true)
                    result.success(controller.phoneStorage())
                }
                "openLogs" -> result.success(true)
                else -> result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, VOICE).setMethodCallHandler { call, result ->
            when (call.method) {
                "speak" -> {
                    voice.speak(call.argument<String>("text") ?: "")
                    result.success(true)
                }
                "stop" -> {
                    voice.stop()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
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

    override fun onDestroy() {
        if (::voice.isInitialized) voice.shutdown()
        super.onDestroy()
    }
}
