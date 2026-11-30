package io.github.waasilaasif.spindle

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Build
import android.util.Size
import java.io.File
import java.io.FileOutputStream

/**
 * Produces small, disk-cached JPEG thumbnails so Flutter never decodes full
 * size cover art (a 3000×3000 embedded PNG would otherwise cost ~36 MB of RAM
 * and a dropped frame or two).
 *
 * Cache key = album id + pixel size. A `.none` marker remembers albums without
 * art so we don't retry them on every scroll.
 */
class ArtworkProvider(private val context: Context) : ArtworkHostApi {

    private val dir: File by lazy { File(context.cacheDir, "art2").apply { mkdirs() } }

    override fun artworkFor(trackUri: String, albumSourceId: String, sizePx: Long): String? {
        val key = albumSourceId.replace(':', '_') + "_" + sizePx
        val jpg = File(dir, "$key.jpg")
        if (jpg.exists()) return jpg.absolutePath
        val none = File(dir, "$key.none")
        if (none.exists()) return null

        val bitmap = try {
            load(Uri.parse(trackUri), sizePx.toInt())
        } catch (e: Exception) {
            null
        }
        if (bitmap == null) {
            none.createNewFile()
            return null
        }
        val tmp = File(dir, "$key.tmp")
        FileOutputStream(tmp).use { bitmap.compress(Bitmap.CompressFormat.JPEG, 88, it) }
        bitmap.recycle()
        tmp.renameTo(jpg) // atomic: readers never see a half-written file
        return jpg.absolutePath
    }

    private fun load(uri: Uri, size: Int): Bitmap? {
        // System thumbnailer first (fast, cached by MediaStore on Android 10+).
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            try {
                return context.contentResolver.loadThumbnail(uri, Size(size, size), null)
            } catch (e: Exception) {
                // Throws for missing art, but also for some valid tags it can't parse
                // (seen on Samsung with downloaded MP3s) — fall through to the raw picture.
            }
        }
        return embedded(uri, size)
    }

    private fun embedded(uri: Uri, size: Int): Bitmap? {
        val mmr = MediaMetadataRetriever()
        try {
            mmr.setDataSource(context, uri)
            val bytes = mmr.embeddedPicture ?: return null
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
            var sample = 1
            while (bounds.outWidth / (sample * 2) >= size && bounds.outHeight / (sample * 2) >= size) sample *= 2
            val opts = BitmapFactory.Options().apply { inSampleSize = sample }
            val decoded = BitmapFactory.decodeByteArray(bytes, 0, bytes.size, opts) ?: return null
            return Bitmap.createScaledBitmap(decoded, size, size, true).also {
                if (it !== decoded) decoded.recycle()
            }
        } catch (e: Exception) {
            return null
        } finally {
            mmr.release()
        }
    }

    /** Called when the user asks to clear the cache (and on large library changes). */
    fun clear() {
        dir.listFiles()?.forEach { it.delete() }
    }
}
