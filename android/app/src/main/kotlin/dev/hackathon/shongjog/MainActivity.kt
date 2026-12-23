package dev.hackathon.shongjog

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val SMS_CHANNEL = "dev.hackathon.shongjog/sms"
    private val AUDIO_CHANNEL = "dev.hackathon.shongjog/audio_track"
    private val LAUNCH_CHANNEL = "dev.hackathon.shongjog/launch"

    private val smsSender by lazy { SmsSender(applicationContext) }
    private lateinit var audioPlugin: AudioTrackPlugin

    private var launchChannel: MethodChannel? = null
    private var pendingAction: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // Android hands back the old intent when it rebuilds the activity or
        // reopens it from Recents. That is not a new tap.
        val replay = savedInstanceState != null ||
            intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        if (!replay) pendingAction = actionIn(intent)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        val action = actionIn(intent) ?: return
        pendingAction = action
        launchChannel?.invokeMethod("onAction", action)
    }

    /** Any app can start this activity, so only the two known words count. */
    private fun actionIn(intent: Intent): String? =
        intent.getStringExtra(EXTRA_ACTION)?.takeIf { it == IM_OK || it == WARNINGS }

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

        launchChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, LAUNCH_CHANNEL)
            .apply {
                setMethodCallHandler { call, result ->
                    if (call.method == "takeAction") {
                        result.success(pendingAction)
                        pendingAction = null
                    } else {
                        result.notImplemented()
                    }
                }
            }
    }

    override fun onDestroy() {
        audioPlugin.dispose()
        super.onDestroy()
    }

    companion object {
        const val EXTRA_ACTION = "dev.hackathon.shongjog.ACTION"
        const val IM_OK = "im_ok"
        const val WARNINGS = "warnings"
    }
}
