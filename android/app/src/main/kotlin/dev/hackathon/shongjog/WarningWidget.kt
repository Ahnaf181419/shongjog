package dev.hackathon.shongjog

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.content.res.Resources
import android.net.Uri
import android.text.format.DateFormat
import android.widget.RemoteViews
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

// Where Dart's shared_preferences plugin keeps its values.
const val PREFS_FILE = "FlutterSharedPreferences"
const val WIDGET_KEYS = "flutter.widget_"
const val LOCALE_KEY = "flutter.pref_locale"

/** The words the widget and the tile show, already in the app's language. */
class WarningStatus(val kind: StatusKind, val title: String, val detail: String)

/**
 * This context in the language picked inside the app. Until one is picked, the
 * same default as LocaleController: English on an English phone, else Bangla.
 */
fun Context.inAppLanguage(): Context {
    val saved = getSharedPreferences(PREFS_FILE, Context.MODE_PRIVATE).all[LOCALE_KEY]
    val phone = Resources.getSystem().configuration.locales[0].language
    val language = if (saved == "en" || (saved != "bn" && phone == "en")) "en" else "bn"
    val config = Configuration(resources.configuration)
    config.setLocale(Locale.forLanguageTag(language))
    return createConfigurationContext(config)
}

/** [context] must come from [inAppLanguage]. */
fun readStatus(context: Context): WarningStatus {
    // `all` instead of getLong, which throws if a value has another type.
    val prefs = context.getSharedPreferences(PREFS_FILE, Context.MODE_PRIVATE).all
    val until = (prefs[WIDGET_KEYS + "until_ms"] as? Number)?.toLong()
    val checked = (prefs[WIDGET_KEYS + "checked_ms"] as? Number)?.toLong()
    val now = System.currentTimeMillis()
    val kind = WidgetRules.kind(prefs[WIDGET_KEYS + "level"] as? String, until, checked, now)

    if (prefs[WIDGET_KEYS + "level"] == "noplace") {
        return WarningStatus(
            StatusKind.UNKNOWN,
            context.getString(R.string.status_no_place),
            context.getString(R.string.status_add_place),
        )
    }

    val warningTitle = (prefs[WIDGET_KEYS + "title"] as? String)?.trim().orEmpty()
    val title = when (kind) {
        StatusKind.UNKNOWN -> context.getString(R.string.status_unknown)
        StatusKind.STALE -> context.getString(R.string.status_stale)
        StatusKind.NONE -> context.getString(R.string.status_none)
        StatusKind.INFO -> warningTitle.ifEmpty { context.getString(R.string.status_info) }
        StatusKind.PREPARE -> warningTitle.ifEmpty { context.getString(R.string.status_prepare) }
        StatusKind.DANGER -> warningTitle.ifEmpty { context.getString(R.string.status_danger) }
    }
    // Android can hold the 30 minute refresh back while the phone sleeps, so
    // the text carries its own times and stays true even when it is late.
    val detail = when (kind) {
        StatusKind.UNKNOWN -> context.getString(R.string.status_open_app)
        StatusKind.STALE -> context.getString(R.string.status_last_checked, time(context, checked!!))
        StatusKind.NONE -> context.getString(R.string.status_checked, time(context, checked!!))
        else -> listOfNotNull(
            until?.takeIf { it > 0 }?.let { context.getString(R.string.status_until, time(context, it)) },
            checked?.takeIf { it in 1..now }
                ?.let { context.getString(R.string.status_checked, time(context, it)) },
        ).joinToString(" · ")
    }
    return WarningStatus(kind, title, detail)
}

/** Day and time, with Bangla digits in Bangla. */
private fun time(context: Context, ms: Long): String {
    val locale = context.resources.configuration.locales[0]
    val skeleton = if (DateFormat.is24HourFormat(context)) "dMMMHm" else "dMMMhm"
    val pattern = DateFormat.getBestDateTimePattern(locale, skeleton)
    return SimpleDateFormat(pattern, locale).format(Date(ms))
}

/**
 * Opens the app at [action]. Nothing is sent from outside the app: a pocket can
 * press a widget, so the app asks first.
 */
fun openApp(context: Context, action: String): Intent =
    Intent(context, MainActivity::class.java)
        .putExtra(MainActivity.EXTRA_ACTION, action)
        // CLEAR_TOP reuses the running MainActivity even when a camera or file
        // picker is open above it, instead of starting a second one.
        .addFlags(
            Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_CLEAR_TOP or
                Intent.FLAG_ACTIVITY_SINGLE_TOP,
        )

/** Each caller needs its own [requestCode], or Android merges their intents. */
fun pending(context: Context, requestCode: Int, intent: Intent): PendingIntent =
    PendingIntent.getActivity(
        context,
        requestCode,
        intent,
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

class WarningWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        manager.updateAppWidget(ids, views(context))
    }

    companion object {
        /** Redraws every copy of the widget. Does nothing when there is none. */
        fun refresh(context: Context) {
            // Null on phones without widget support.
            val manager: AppWidgetManager? = AppWidgetManager.getInstance(context)
            manager?.updateAppWidget(ComponentName(context, WarningWidget::class.java), views(context))
        }

        // Every word is set here, not in the layout: the launcher would
        // otherwise fill it in the phone's language, not the app's.
        private fun views(base: Context): RemoteViews {
            val context = base.inAppLanguage()
            val status = readStatus(context)
            val dial = Intent(Intent.ACTION_DIAL, Uri.parse("tel:999"))
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            return RemoteViews(base.packageName, R.layout.warning_widget).apply {
                setInt(R.id.widget_tone, "setImageLevel", status.kind.ordinal)
                setTextViewText(R.id.widget_title, status.title)
                setTextViewText(R.id.widget_detail, status.detail)
                setTextViewText(R.id.widget_ok, context.getString(R.string.im_ok))
                setTextViewText(R.id.widget_999, context.getString(R.string.number_999))
                setContentDescription(R.id.widget_999, context.getString(R.string.call_999))
                setOnClickPendingIntent(R.id.widget_status, pending(base, 1, openApp(base, MainActivity.WARNINGS)))
                setOnClickPendingIntent(R.id.widget_ok, pending(base, 2, openApp(base, MainActivity.IM_OK)))
                setOnClickPendingIntent(R.id.widget_999, pending(base, 3, dial))
            }
        }
    }
}
