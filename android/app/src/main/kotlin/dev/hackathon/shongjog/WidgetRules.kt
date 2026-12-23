package dev.hackathon.shongjog

/** The order is also the level list in res/drawable/widget_tone.xml. */
enum class StatusKind { UNKNOWN, STALE, NONE, INFO, PREPARE, DANGER }

/**
 * What the widget and the tile may claim. Nothing here touches Android.
 *
 * A widget can sit on the home screen for days with no internet, so old news
 * must never look like "all clear":
 * - "No warning" needs a check from the last 6 hours. After that it is STALE,
 *   which only says when we last checked.
 * - A warning stays up until its own end time, however old the check is,
 *   because being offline does not end a cyclone. Without an end time it lasts
 *   24 hours from the check, as in the app (cap_alert.dart).
 * - After a warning ends it is STALE too, not "no warning": nobody has asked
 *   since whether a new one was sent.
 * - Never checked, an unknown word, or a check "in the future" (the phone's
 *   clock was moved) is UNKNOWN.
 */
object WidgetRules {
    private const val HOUR_MS = 60 * 60 * 1000L

    fun kind(level: String?, untilMs: Long?, checkedMs: Long?, nowMs: Long): StatusKind {
        val checked = checkedMs?.takeIf { it in 1..nowMs }
        val old = if (checked == null) StatusKind.UNKNOWN else StatusKind.STALE
        val warning = when (level) {
            "info" -> StatusKind.INFO
            "prepare" -> StatusKind.PREPARE
            "danger" -> StatusKind.DANGER
            "none" -> {
                val fresh = checked != null && nowMs - checked <= 6 * HOUR_MS
                return if (fresh) StatusKind.NONE else old
            }
            else -> return StatusKind.UNKNOWN
        }
        val end = untilMs?.takeIf { it > 0 } ?: checked?.plus(24 * HOUR_MS)
        return if (end != null && nowMs < end) warning else old
    }
}
