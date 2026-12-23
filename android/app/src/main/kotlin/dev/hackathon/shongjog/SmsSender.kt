package dev.hackathon.shongjog

import android.app.Activity
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.telephony.SmsManager
import android.telephony.SubscriptionManager
import android.util.Log
import androidx.core.content.ContextCompat
import java.util.concurrent.atomic.AtomicInteger

/**
 * Sends one emergency SMS and reports what the radio actually did.
 *
 * Bangla is UCS-2: 70 characters per message, 67 per part. Every emergency
 * body here is longer, so it must go out as a multipart message. Handing a
 * long body to sendTextMessage() makes Android drop it, and with no
 * sentIntent nobody is told.
 */
class SmsSender(private val context: Context) {

    private val main = Handler(Looper.getMainLooper())

    /** [done] is called exactly once, on the main thread. */
    fun send(to: String, body: String, done: (Boolean) -> Unit) {
        val action = "${context.packageName}.SMS_SENT.${nextId.incrementAndGet()}"
        var finished = false
        var receiver: BroadcastReceiver? = null

        fun finish(ok: Boolean) {
            if (finished) return
            finished = true
            main.removeCallbacksAndMessages(action)
            receiver?.let { runCatching { context.unregisterReceiver(it) } }
            done(ok)
        }

        try {
            val sms = manager()
            val parts = split(body)
            var waiting = parts.size

            receiver = object : BroadcastReceiver() {
                override fun onReceive(c: Context, i: Intent) {
                    // One lost part makes the whole message unreadable.
                    if (resultCode != Activity.RESULT_OK) {
                        // The code only: never the number or the message.
                        Log.w(TAG, "part refused, code $resultCode")
                        finish(false)
                    } else if (--waiting == 0) {
                        finish(true)
                    }
                }
            }
            ContextCompat.registerReceiver(
                context, receiver, IntentFilter(action),
                ContextCompat.RECEIVER_NOT_EXPORTED,
            )

            val sent = ArrayList(parts.indices.map { part ->
                PendingIntent.getBroadcast(
                    context, part,
                    Intent(action).setPackage(context.packageName),
                    PendingIntent.FLAG_ONE_SHOT or PendingIntent.FLAG_IMMUTABLE,
                )
            })
            sms.sendMultipartTextMessage(to, null, parts, sent, null)

            // No answer from the radio is "not sent": the queue retries, and a
            // duplicate SOS is better than a lost one.
            main.postAtTime({ finish(false) }, action,
                android.os.SystemClock.uptimeMillis() + TIMEOUT_MS)
        } catch (e: Exception) {
            Log.w(TAG, "could not send: ${e.javaClass.simpleName}")
            finish(false)
        }
    }

    /**
     * Not SmsManager.divideMessage(): on some networks that reads the SIM's
     * group id and throws SecurityException without READ_PHONE_STATE, a
     * permission no one should have to grant to ask for help.
     *
     * ponytail: every body is treated as UCS-2, which is what Bangla needs. A
     * pure-ASCII body would cost more parts than necessary.
     */
    private fun split(body: String): ArrayList<String> {
        val parts = ArrayList<String>()
        if (body.length <= SINGLE_MAX) return parts.apply { add(body) }
        var from = 0
        while (from < body.length) {
            var to = minOf(from + PART_MAX, body.length)
            // Never cut an emoji in half.
            if (to < body.length && body[to - 1].isHighSurrogate()) to--
            parts.add(body.substring(from, to))
            from = to
        }
        return parts
    }

    /**
     * On dual-SIM phones set to "ask every time" there is no default SMS SIM,
     * and Android would open a SIM chooser in the middle of an emergency. Use
     * the phone's default SIM instead.
     */
    private fun manager(): SmsManager {
        val sub = SmsManager.getDefaultSmsSubscriptionId().takeIf { it >= 0 }
            ?: SubscriptionManager.getDefaultSubscriptionId()
        @Suppress("DEPRECATION")
        return when {
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.S -> {
                val m = context.getSystemService(SmsManager::class.java)
                if (sub >= 0) m.createForSubscriptionId(sub) else m
            }
            sub >= 0 -> SmsManager.getSmsManagerForSubscriptionId(sub)
            else -> SmsManager.getDefault()
        }
    }

    private companion object {
        const val TAG = "SmsSender"
        const val SINGLE_MAX = 70
        const val PART_MAX = 67
        const val TIMEOUT_MS = 30_000L
        val nextId = AtomicInteger()
    }
}
