package dev.hackathon.shongjog

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val SMS_CHANNEL = "dev.hackathon.shongjog/sms"
    private val AUDIO_CHANNEL = "dev.hackathon.shongjog/audio_track"

    private val smsSender by lazy { SmsSender(applicationContext) }
    private lateinit var audioPlugin: AudioTrackPlugin

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SMS_CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "sendSms") {
                    val to = call.argument<String>("to") ?: ""
                    val body = call.argument<String>("body") ?: ""
                    smsSender.send(to, body) { ok -> result.success(ok) }
                } else {
                    result.notImplemented()
                }
            }

        audioPlugin = AudioTrackPlugin(this)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, AUDIO_CHANNEL)
            .setMethodCallHandler(audioPlugin)
    }

    override fun onDestroy() {
        audioPlugin.dispose()
        super.onDestroy()
    }
}
