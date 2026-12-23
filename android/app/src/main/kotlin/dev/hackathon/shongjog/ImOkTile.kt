package dev.hackathon.shongjog

import android.annotation.SuppressLint
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService

/** Quick-settings button that opens the app at "I'm OK". It sends nothing. */
class ImOkTile : TileService() {

    /** Runs each time the shade opens, so the status is worked out afresh. */
    override fun onStartListening() {
        val tile = qsTile ?: return
        val context = inAppLanguage()
        val status = readStatus(context)
        // For a stale status the time of the last check says more.
        val line = if (status.kind == StatusKind.STALE) status.detail else status.title
        tile.label = context.getString(R.string.im_ok)
        tile.contentDescription = "${tile.label}. $line"
        // A button, not a switch, so it is never "on".
        tile.state = Tile.STATE_INACTIVE
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) tile.subtitle = line
        tile.updateTile()
    }

    override fun onClick() {
        if (isLocked) unlockAndRun { open() } else open()
    }

    @SuppressLint("StartActivityAndCollapseDeprecated")
    private fun open() {
        val intent = openApp(this, MainActivity.IM_OK)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startActivityAndCollapse(pending(this, 4, intent))
        } else {
            @Suppress("DEPRECATION")
            startActivityAndCollapse(intent)
        }
    }
}
