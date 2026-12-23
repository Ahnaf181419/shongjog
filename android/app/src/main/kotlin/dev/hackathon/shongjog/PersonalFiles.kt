package dev.hackathon.shongjog

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.Executors

/**
 * Saves and opens the backup file through Android's own file picker, so the
 * app needs no storage permission, and restarts the app after its data was
 * replaced or deleted.
 */
class PersonalFiles(private val activity: Activity) : MethodChannel.MethodCallHandler {

    private val worker = Executors.newSingleThreadExecutor()
    private var waiting: MethodChannel.Result? = null
    private var toSave: ByteArray? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "save" -> {
                val bytes = call.argument<ByteArray>("bytes")
                val name = call.argument<String>("name")
                if (bytes == null || name == null) {
                    result.error("args", null, null)
                    return
                }
                val pick = Intent(Intent.ACTION_CREATE_DOCUMENT)
                    .addCategory(Intent.CATEGORY_OPENABLE)
                    .setType("application/octet-stream")
                    .putExtra(Intent.EXTRA_TITLE, name)
                ask(pick, SAVE, bytes, result)
            }
            "open" -> {
                val pick = Intent(Intent.ACTION_OPEN_DOCUMENT)
                    .addCategory(Intent.CATEGORY_OPENABLE)
                    .setType("*/*")
                ask(pick, OPEN, null, result)
            }
            "restart" -> restart()
            else -> result.notImplemented()
        }
    }

    private fun ask(pick: Intent, code: Int, bytes: ByteArray?, result: MethodChannel.Result) {
        if (waiting != null) {
            result.error("busy", null, null)
            return
        }
        try {
            waiting = result
            toSave = bytes
            @Suppress("DEPRECATION")
            activity.startActivityForResult(pick, code)
        } catch (e: ActivityNotFoundException) {
            waiting = null
            toSave = null
            result.error("no_picker", null, null)
        }
    }

    /** True when the answer was for us. Null means the person went back. */
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != SAVE && requestCode != OPEN) return false
        val result = waiting
        val bytes = toSave
        waiting = null
        toSave = null
        val uri = data?.data?.takeIf { resultCode == Activity.RESULT_OK }
        if (uri == null) {
            result?.success(null)
            return true
        }
        worker.execute {
            val answer: Any? = try {
                if (requestCode == OPEN) {
                    if (result == null) null else read(uri)
                } else if (bytes != null && write(uri, bytes)) {
                    true
                } else {
                    // No bytes: Android closed the app behind the picker. An
                    // empty file must not pass for a backup, but an older one
                    // picked again is still whole.
                    if (bytes != null || read(uri).isEmpty()) discard(uri)
                    false
                }
            } catch (e: Exception) {
                if (bytes != null) discard(uri)
                false
            }
            activity.runOnUiThread {
                if (answer == false) result?.error("file", null, null)
                else result?.success(answer)
            }
        }
        return true
    }

    private fun read(uri: Uri): ByteArray =
        activity.contentResolver.openInputStream(uri)!!.use { input ->
            val out = ByteArrayOutputStream()
            val part = ByteArray(64 * 1024)
            while (true) {
                val n = input.read(part)
                if (n < 0) break
                out.write(part, 0, n)
                // A wrong pick, such as a film, must not fill the memory.
                if (out.size() > MAX_BYTES) break
            }
            out.toByteArray()
        }

    /** Reads the file back: only then is it saved. */
    private fun write(uri: Uri, bytes: ByteArray): Boolean {
        activity.contentResolver.openOutputStream(uri, "wt")!!.use { it.write(bytes) }
        return read(uri).contentEquals(bytes)
    }

    private fun discard(uri: Uri) {
        try {
            DocumentsContract.deleteDocument(activity.contentResolver, uri)
        } catch (e: Exception) {
            // Not every storage app allows it.
        }
    }

    /**
     * Starts the app afresh, so that nothing it still holds in memory is
     * written over the new state.
     */
    private fun restart() {
        // Most preference changes reach the disk a moment later, and a process
        // that ends does not wait. An empty commit writes what is outstanding.
        File(activity.applicationInfo.dataDir, "shared_prefs").listFiles()
            ?.filter { it.extension == "xml" }
            ?.forEach {
                activity.getSharedPreferences(it.nameWithoutExtension, Activity.MODE_PRIVATE)
                    .edit().commit()
            }
        activity.startActivity(Intent.makeRestartActivityTask(activity.componentName))
        Runtime.getRuntime().exit(0)
    }

    companion object {
        private const val SAVE = 4301
        private const val OPEN = 4302
        private const val MAX_BYTES = 20 * 1024 * 1024
    }
}
