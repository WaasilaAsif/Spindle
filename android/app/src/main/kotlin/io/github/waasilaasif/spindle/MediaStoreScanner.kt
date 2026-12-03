package io.github.waasilaasif.spindle

import android.content.ContentUris
import android.content.Context
import android.database.ContentObserver
import android.database.Cursor
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.provider.MediaStore.Audio.Media
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

/**
 * Reads the device audio library from MediaStore. Files are never copied:
 * we keep their content:// URIs and play them in place.
 *
 * Every method except [setChangeListening] is called by Pigeon on a background
 * task queue, so blocking I/O here never touches the UI thread.
 */
class MediaStoreScanner(
    private val context: Context,
    private val flutterApi: LibraryFlutterApi,
) : LibraryHostApi {

    private val collection: Uri =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            Media.getContentUri(MediaStore.VOLUME_EXTERNAL)
        } else {
            Media.EXTERNAL_CONTENT_URI
        }

    // Excludes ringtones, alarms and notification sounds.
    private val selection = "${Media.IS_MUSIC} != 0"

    override fun sdkInt(): Long = Build.VERSION.SDK_INT.toLong()

    /** Music in folders the user added (Settings → Added folders). */
    private val folders = FolderSource(context)

    override fun queryStamps(): List<StampMsg> {
        val out = ArrayList<StampMsg>(4096)
        // Paths are only needed to skip duplicates when folders were added.
        val withPaths = folders.folders().isNotEmpty() &&
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q
        val known = HashSet<String>()
        val projection = if (withPaths) {
            arrayOf(Media._ID, Media.DATE_MODIFIED, Media.SIZE,
                Media.VOLUME_NAME, Media.RELATIVE_PATH, Media.DISPLAY_NAME)
        } else {
            arrayOf(Media._ID, Media.DATE_MODIFIED, Media.SIZE)
        }
        context.contentResolver.query(collection, projection, selection, null, null)?.use { c ->
            val id = c.getColumnIndexOrThrow(Media._ID)
            val mod = c.getColumnIndexOrThrow(Media.DATE_MODIFIED)
            val size = c.getColumnIndexOrThrow(Media.SIZE)
            while (c.moveToNext()) {
                out.add(StampMsg("ms:${c.getLong(id)}", c.getLong(mod) * 1000L, c.getLong(size)))
                if (withPaths) known += FolderSource.mediaStoreKey(c.str(3), c.str(4), c.str(5))
            }
        }
        out += folders.stamps(known)
        return out
    }

    override fun queryTracks(sourceIds: List<String>): List<TrackMsg> {
        val (saf, ms) = sourceIds.partition { it.startsWith("saf:") }
        val ids = ms.mapNotNull { it.removePrefix("ms:").toLongOrNull() }
        val out = ArrayList<TrackMsg>(sourceIds.size)
        // SQLite limits bound parameters (999 on old versions), so chunk.
        for (chunk in ids.chunked(500)) {
            val placeholders = chunk.joinToString(",") { "?" }
            val args = chunk.map { it.toString() }.toTypedArray()
            context.contentResolver.query(
                collection, projection(), "${Media._ID} IN ($placeholders)", args, null,
            )?.use { c -> readTracks(c, out) }
        }
        out += folders.tracks(saf)
        return out
    }

    private fun projection(): Array<String> {
        val cols = mutableListOf(
            Media._ID, Media.TITLE, Media.ARTIST, Media.ALBUM, Media.ALBUM_ID,
            Media.DURATION, Media.SIZE, Media.MIME_TYPE, Media.DATE_ADDED,
            Media.DATE_MODIFIED, Media.TRACK, Media.YEAR, Media.DISPLAY_NAME,
            "album_artist",
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            cols += Media.RELATIVE_PATH
            cols += Media.VOLUME_NAME
        } else {
            @Suppress("DEPRECATION")
            cols += Media.DATA
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            cols += Media.DISC_NUMBER
            cols += Media.GENRE // genre column exists from Android 11
        }
        return cols.toTypedArray()
    }

    private fun readTracks(c: Cursor, out: MutableList<TrackMsg>) {
        fun idx(name: String) = c.getColumnIndex(name)
        val iId = idx(Media._ID); val iTitle = idx(Media.TITLE); val iArtist = idx(Media.ARTIST)
        val iAlbum = idx(Media.ALBUM); val iAlbumId = idx(Media.ALBUM_ID)
        val iDur = idx(Media.DURATION); val iSize = idx(Media.SIZE); val iMime = idx(Media.MIME_TYPE)
        val iAdded = idx(Media.DATE_ADDED); val iMod = idx(Media.DATE_MODIFIED)
        val iTrack = idx(Media.TRACK); val iYear = idx(Media.YEAR); val iName = idx(Media.DISPLAY_NAME)
        val iAlbumArtist = idx("album_artist")
        val iRel = idx("relative_path"); val iVol = idx("volume_name"); val iData = idx("_data")
        val iDisc = idx("disc_number")
        val iGenre = idx("genre")

        while (c.moveToNext()) {
            val id = c.getLong(iId)
            val fileName = c.str(iName)
            val rawTrack = c.intOrNull(iTrack)
            // Before Android 11, TRACK encodes disc as thousands: 2005 = disc 2, track 5.
            val disc = c.str(iDisc).substringBefore('/').toIntOrNull()
                ?: rawTrack?.takeIf { it >= 1000 }?.div(1000)
            val track = rawTrack?.let { if (it >= 1000) it % 1000 else it }?.takeIf { it > 0 }

            out.add(
                TrackMsg(
                    sourceId = "ms:$id",
                    uri = ContentUris.withAppendedId(Media.EXTERNAL_CONTENT_URI, id).toString(),
                    folder = folderOf(c, iRel, iVol, iData),
                    fileName = fileName,
                    title = c.str(iTitle).ifBlank { fileName.substringBeforeLast('.') },
                    artist = c.tag(iArtist),
                    album = c.tag(iAlbum),
                    albumArtist = c.tag(iAlbumArtist),
                    albumSourceId = "ms:${c.getLong(iAlbumId)}",
                    durationMs = c.getLong(iDur),
                    sizeBytes = c.getLong(iSize),
                    mimeType = c.str(iMime),
                    dateAddedMs = c.getLong(iAdded) * 1000L,
                    dateModifiedMs = c.getLong(iMod) * 1000L,
                    trackNumber = track?.toLong(),
                    discNumber = disc?.toLong(),
                    year = c.intOrNull(iYear)?.takeIf { it > 0 }?.toLong(),
                    genre = c.tag(iGenre),
                ),
            )
        }
    }

    /** Human-readable folder, e.g. `Music/Albums/Foo` (SD cards get a `[volume]/` prefix). */
    private fun folderOf(c: Cursor, iRel: Int, iVol: Int, iData: Int): String {
        if (iRel >= 0) {
            val rel = c.str(iRel).trimEnd('/')
            val vol = c.str(iVol)
            return if (vol.isEmpty() || vol == MediaStore.VOLUME_EXTERNAL_PRIMARY) rel else "[$vol]/$rel"
        }
        val data = c.str(iData)
        val parent = data.substringBeforeLast('/', "")
        return parent.removePrefix("/storage/emulated/0/").removePrefix("/storage/emulated/0")
    }

    // --- change notifications -------------------------------------------------

    private val mainHandler = Handler(Looper.getMainLooper())
    // Pigeon's Dart callbacks are suspend functions; they're called from this
    // main-thread scope, which dispose() cancels with the Flutter engine.
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private val notifyRunnable = Runnable {
        scope.launch { runCatching { flutterApi.onMediaStoreChanged() } }
    }
    private var observer: ContentObserver? = null

    override fun setChangeListening(enabled: Boolean) {
        val resolver = context.contentResolver
        observer?.let { resolver.unregisterContentObserver(it) }
        observer = null
        if (!enabled) return
        observer = object : ContentObserver(mainHandler) {
            override fun onChange(selfChange: Boolean) {
                // MediaStore fires many events per file copy; debounce to one rescan.
                mainHandler.removeCallbacks(notifyRunnable)
                mainHandler.postDelayed(notifyRunnable, DEBOUNCE_MS)
            }
        }.also { resolver.registerContentObserver(collection, true, it) }
    }

    fun dispose() {
        setChangeListening(false)
        mainHandler.removeCallbacks(notifyRunnable)
        scope.cancel()
    }

    companion object {
        private const val DEBOUNCE_MS = 2000L
    }
}

private fun Cursor.str(i: Int): String = if (i < 0 || isNull(i)) "" else getString(i) ?: ""
private fun Cursor.intOrNull(i: Int): Int? = if (i < 0 || isNull(i)) null else getInt(i)

/** MediaStore reports missing tags as `<unknown>`; normalise to empty. */
private fun Cursor.tag(i: Int): String = str(i).let { if (it == MediaStore.UNKNOWN_STRING) "" else it.trim() }
