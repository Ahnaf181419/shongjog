package dev.hackathon.shongjog

import android.content.Intent
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val SMS_CHANNEL = "dev.hackathon.shongjog/sms"
    private val AUDIO_CHANNEL = "dev.hackathon.shongjog/audio_track"
    private val LAUNCH_CHANNEL = "dev.hackathon.shongjog/launch"
    private val FILES_CHANNEL = "dev.hackathon.shongjog/files"
    private val SCREEN_CHANNEL = "dev.hackathon.shongjog/screen"

    private val smsSender by lazy { SmsSender(applicationContext) }
    private val personalFiles by lazy { PersonalFiles(this) }
    private lateinit var audioPlugin: AudioTrackPlugin

    private var launchChannel: MethodChannel? = null
    private var pendingAction: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // Android hands back the old intent when it rebuilds the activity or
        // reopens it from Recents. That is not a new tap.
        val replay = savedInstanceState != null ||
            intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        // An app that opens a link without NEW_TASK would get a second copy of
        // this one inside its own window. Hand the link to the real one.
        val stray = !replay && linkIn(intent) != null &&
            intent.flags and Intent.FLAG_ACTIVITY_NEW_TASK == 0
        if (!replay && !stray) pendingAction = actionIn(intent)
        super.onCreate(savedInstanceState)
        if (stray) {
            startActivity(
                Intent(Intent.ACTION_VIEW, intent.data, this, MainActivity::class.java)
                    .addFlags(
                        Intent.FLAG_ACTIVITY_NEW_TASK or
                            Intent.FLAG_ACTIVITY_CLEAR_TOP or
                            Intent.FLAG_ACTIVITY_SINGLE_TOP,
                    ),
            )
            finish()
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        val action = actionIn(intent) ?: return
        pendingAction = action
        launchChannel?.invokeMethod("onAction", action)
    }

    /**
     * Any app can start this activity, so only the two known words and a
     * pairing link count.
     */
    private fun actionIn(intent: Intent): String? =
        intent.getStringExtra(EXTRA_ACTION)?.takeIf { it == IM_OK || it == WARNINGS }
            ?: linkIn(intent)

    /** Dart checks the rest of the link, and asks before using it. */
    private fun linkIn(intent: Intent): String? {
        val uri = intent.data?.takeIf { intent.action == Intent.ACTION_VIEW } ?: return null
        if (uri.scheme != "shongjog" || uri.host != "pair") return null
        return uri.toString().takeIf { it.length <= 1200 }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (personalFiles.onActivityResult(requestCode, resultCode, data)) return
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // First aid is read with both hands busy: the screen must not go dark.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SCREEN_CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "keepOn") {
                    val flag = WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
                    if (call.arguments == true) window.addFlags(flag)
                    else window.clearFlags(flag)
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }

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

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, FILES_CHANNEL)
            .setMethodCallHandler(personalFiles)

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
