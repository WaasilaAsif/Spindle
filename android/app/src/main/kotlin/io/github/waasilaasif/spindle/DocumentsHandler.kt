package io.github.waasilaasif.spindle

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.provider.OpenableColumns
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/**
 * Opens and saves small text files (playlists) with the system file picker.
 * The Storage Access Framework grants access to just the picked file, so no
 * storage permission is needed.
 */
class DocumentsHandler(private val activity: Activity) : DocumentsHostApi {
    private var pending: CompletableDeferred<Uri?>? = null

    override suspend fun openTextDocument(mimeTypes: List<String>): String? {
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
            // Phones label .m3u8 files inconsistently; offer the usual types.
            if (mimeTypes.isNotEmpty()) putExtra(Intent.EXTRA_MIME_TYPES, mimeTypes.toTypedArray())
        }
        val uri = pick(intent, REQUEST_OPEN) ?: return null
        return withContext(Dispatchers.IO) {
            activity.contentResolver.openInputStream(uri)?.use { input ->
                val bytes = input.readNBytesCompat(MAX_BYTES)
                String(bytes, Charsets.UTF_8)
            }
        }
    }

    override suspend fun saveTextDocument(fileName: String, mimeType: String, content: String): Boolean {
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = mimeType
            putExtra(Intent.EXTRA_TITLE, fileName)
        }
        val uri = pick(intent, REQUEST_SAVE) ?: return false
        withContext(Dispatchers.IO) {
            // "wt" truncates if the user picked an existing file.
            activity.contentResolver.openOutputStream(uri, "wt")?.use {
                it.write(content.toByteArray(Charsets.UTF_8))
            } ?: error("Could not open the file for writing")
        }
        return true
    }

    override suspend fun addFolder(): FolderMsg? {
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
            addFlags(
                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                    Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION,
            )
        }
        val tree = pick(intent, REQUEST_FOLDER) ?: return null
        // Keep access after restarts; Android lists it in persistedUriPermissions.
        activity.contentResolver.takePersistableUriPermission(
            tree, Intent.FLAG_GRANT_READ_URI_PERMISSION,
        )
        return FolderMsg(tree.toString(), FolderSource.labelOf(tree))
    }

    override suspend fun pickVideo(): VideoMsg? {
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "video/*"
        }
        val uri = pick(intent, REQUEST_VIDEO) ?: return null
        return withContext(Dispatchers.IO) {
            var name = "Video"
            var size = 0L
            activity.contentResolver.query(
                uri, arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE), null, null, null,
            )?.use { c ->
                if (c.moveToFirst()) {
                    c.getString(0)?.let { name = it }
                    if (!c.isNull(1)) size = c.getLong(1)
                }
            }
            VideoMsg(uri.toString(), name, size)
        }
    }

    override fun addedFolders(): List<FolderMsg> =
        FolderSource(activity).folders().map { FolderMsg(it.toString(), FolderSource.labelOf(it)) }

    override fun removeFolder(uri: String) {
        try {
            activity.contentResolver.releasePersistableUriPermission(
                Uri.parse(uri), Intent.FLAG_GRANT_READ_URI_PERMISSION,
            )
        } catch (e: SecurityException) {
            // Already gone.
        }
    }

    private suspend fun pick(intent: Intent, code: Int): Uri? {
        pending?.complete(null) // only one picker at a time
        val d = CompletableDeferred<Uri?>()
        pending = d
        activity.startActivityForResult(intent, code)
        return d.await()
    }

    /** Called from MainActivity.onActivityResult; true if it was ours. */
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode !in listOf(REQUEST_OPEN, REQUEST_SAVE, REQUEST_FOLDER, REQUEST_VIDEO)) return false
        val d = pending ?: return true
        pending = null
        d.complete(if (resultCode == Activity.RESULT_OK) data?.data else null)
        return true
    }

    fun dispose() {
        pending?.complete(null)
        pending = null
    }

    private fun java.io.InputStream.readNBytesCompat(max: Int): ByteArray {
        val out = java.io.ByteArrayOutputStream()
        val buf = ByteArray(8192)
        while (out.size() < max) {
            val n = read(buf)
            if (n < 0) break
            out.write(buf, 0, n)
        }
        return out.toByteArray()
    }

    companion object {
        private const val REQUEST_OPEN = 4101
        private const val REQUEST_SAVE = 4102
        private const val REQUEST_FOLDER = 4103
        private const val REQUEST_VIDEO = 4104
        private const val MAX_BYTES = 4 * 1024 * 1024 // playlists are tiny
    }
}
