package dev.hackathon.shongjog

import android.app.Application
import android.content.SharedPreferences

/**
 * Redraws the widget when Dart saves a new warning status or language. It sits
 * here and not in MainActivity because the background check runs with no screen.
 *
 * Extends the plain Application, which is what Flutter's own `${applicationName}`
 * placeholder stands for, so the engine and plugins start as before.
 */
class ShongjogApp : Application() {
    // A field on purpose: SharedPreferences holds its listeners weakly, so a
    // local one would be garbage collected and stop working.
    private val widgetRefresher =
        SharedPreferences.OnSharedPreferenceChangeListener { _, key ->
            // Null means everything was cleared.
            if (key == null || key == LOCALE_KEY || key.startsWith(WIDGET_KEYS)) {
                WarningWidget.refresh(this)
            }
        }

    override fun onCreate() {
        super.onCreate()
        getSharedPreferences(PREFS_FILE, MODE_PRIVATE)
            .registerOnSharedPreferenceChangeListener(widgetRefresher)
    }
}
