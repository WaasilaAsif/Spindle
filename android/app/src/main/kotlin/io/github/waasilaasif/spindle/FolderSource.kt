package io.github.waasilaasif.spindle

import android.content.Context
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.provider.DocumentsContract
import android.provider.DocumentsContract.Document
import java.security.MessageDigest

/**
 * Music in folders the user added with the system folder picker — for files
 * MediaStore doesn't index (e.g. folders with a `.nomedia` file). Android
 * remembers the grants (persisted URI permissions), so they are the list of
 * added folders; nothing else to store.
 *
 * Files are read in place through their document URIs, like MediaStore ones.
 * Called on the scanner's background task queue.
 */
class FolderSource(private val context: Context) {

    private class Doc(
        val uri: Uri,
        val folder: String,
        val name: String,
        val mime: String,
        val modifiedMs: Long,
        val size: Long,
    )

    /** Docs seen by the last [stamps] walk, so [tracks] needn't re-query. */
    private val seen = HashMap<String, Doc>()

    fun folders(): List<Uri> = context.contentResolver.persistedUriPermissions
        .filter { it.isReadPermission && DocumentsContract.isTreeUri(it.uri) }
        .map { it.uri }

    /**
     * Audio files in all added folders, minus those MediaStore already has
     * ([mediaStorePaths]: "volume:relative/path/name", lower-case), so a
     * folder that is partly indexed doesn't show songs twice.
     */
    fun stamps(mediaStorePaths: Set<String>): List<StampMsg> {
        seen.clear()
        val out = ArrayList<StampMsg>()
        for (tree in folders()) {
            val rootId = DocumentsContract.getTreeDocumentId(tree)
            walk(tree, rootId, depth = 0) { doc, docId ->
                if (pathKey(docId) in mediaStorePaths) return@walk
                val id = "saf:${doc.uri}"
                seen[id] = doc
                out.add(StampMsg(id, doc.modifiedMs, doc.size))
            }
        }
        return out
    }

    private fun walk(tree: Uri, parentId: String, depth: Int, onFile: (Doc, String) -> Unit) {
        if (depth > MAX_DEPTH) return
        val children = DocumentsContract.buildChildDocumentsUriUsingTree(tree, parentId)
        val cols = arrayOf(
            Document.COLUMN_DOCUMENT_ID, Document.COLUMN_DISPLAY_NAME, Document.COLUMN_MIME_TYPE,
            Document.COLUMN_LAST_MODIFIED, Document.COLUMN_SIZE,
        )
        val dirs = ArrayList<String>()
        try {
            context.contentResolver.query(children, cols, null, null, null)?.use { c ->
                while (c.moveToNext()) {
                    val docId = c.getString(0) ?: continue
                    val name = c.getString(1) ?: ""
                    val mime = c.getString(2) ?: ""
                    if (mime == Document.MIME_TYPE_DIR) {
                        if (!name.startsWith('.')) dirs += docId
                    } else if (isAudio(name, mime)) {
                        val uri = DocumentsContract.buildDocumentUriUsingTree(tree, docId)
                        onFile(
                            Doc(uri, folderOf(docId), name, mime, c.getLong(3), c.getLong(4)),
                            docId,
                        )
                    }
                }
            }
        } catch (e: Exception) {
            // Folder vanished or access was revoked: skip it.
            return
        }
        for (d in dirs) walk(tree, d, depth + 1, onFile)
    }

    /** Full metadata for "saf:" ids, read from the files' own tags. */
    fun tracks(sourceIds: List<String>): List<TrackMsg> {
        val out = ArrayList<TrackMsg>(sourceIds.size)
        for (id in sourceIds) {
            val doc = seen[id] ?: continue
            readTags(id, doc)?.let { out += it }
        }
        return out
    }

    private fun readTags(id: String, doc: Doc): TrackMsg? {
        val mmr = MediaMetadataRetriever()
        try {
            mmr.setDataSource(context, doc.uri)
            fun tag(key: Int) = mmr.extractMetadata(key)?.trim().orEmpty()
            val title = tag(MediaMetadataRetriever.METADATA_KEY_TITLE)
            val artist = tag(MediaMetadataRetriever.METADATA_KEY_ARTIST)
            val album = tag(MediaMetadataRetriever.METADATA_KEY_ALBUM)
            val albumArtist = tag(MediaMetadataRetriever.METADATA_KEY_ALBUMARTIST)
            // "3/12" → 3
            fun num(key: Int) = tag(key).substringBefore('/').trim().toLongOrNull()?.takeIf { it > 0 }
            val year = num(MediaMetadataRetriever.METADATA_KEY_YEAR)
                ?: tag(MediaMetadataRetriever.METADATA_KEY_DATE).take(4).toLongOrNull()
            return TrackMsg(
                sourceId = id,
                uri = doc.uri.toString(),
                folder = doc.folder,
                fileName = doc.name,
                title = title.ifBlank { doc.name.substringBeforeLast('.') },
                artist = artist,
                album = album,
                albumArtist = albumArtist,
                // Groups art by album; there is no MediaStore album id here.
                albumSourceId = "saf:" + hash(
                    if (album.isEmpty()) doc.folder else "${albumArtist.ifEmpty { artist }}|$album",
                ),
                durationMs = tag(MediaMetadataRetriever.METADATA_KEY_DURATION).toLongOrNull() ?: 0L,
                sizeBytes = doc.size,
                mimeType = doc.mime,
                dateAddedMs = doc.modifiedMs,
                dateModifiedMs = doc.modifiedMs,
                trackNumber = num(MediaMetadataRetriever.METADATA_KEY_CD_TRACK_NUMBER),
                discNumber = num(MediaMetadataRetriever.METADATA_KEY_DISC_NUMBER),
                year = year?.takeIf { it > 0 },
                genre = tag(MediaMetadataRetriever.METADATA_KEY_GENRE),
            )
        } catch (e: Exception) {
            return null // unreadable/corrupt file: leave it out
        } finally {
            mmr.release()
        }
    }

    companion object {
        private const val MAX_DEPTH = 12
        private val audioExt = setOf(
            "mp3", "m4a", "aac", "flac", "ogg", "oga", "opus", "wav", "wma", "mka", "amr", "3gp",
        )

        fun isAudio(name: String, mime: String): Boolean =
            mime.startsWith("audio/") || name.substringAfterLast('.', "").lowercase() in audioExt

        /**
         * "primary:Music/Old/a.mp3" → "Music/Old" (same as MediaStore folders);
         * SD cards → "[1234-abcd]/Music"; other providers → "[added]/…".
         */
        fun folderOf(docId: String): String {
            val colon = docId.indexOf(':')
            if (colon < 0) return "[added]"
            val vol = docId.substring(0, colon)
            val parent = docId.substring(colon + 1).substringBeforeLast('/', "")
            return if (vol == "primary") parent else "[${vol.lowercase()}]/$parent".trimEnd('/')
        }

        /** "primary:Music/a.mp3" → "primary:music/a.mp3" (matches [mediaStoreKey]). */
        fun pathKey(docId: String): String = docId.lowercase()

        fun mediaStoreKey(volume: String, relativePath: String, name: String): String {
            val vol = if (volume.isEmpty() || volume == "external_primary") "primary" else volume
            val rel = relativePath.trimEnd('/')
            return "$vol:${if (rel.isEmpty()) name else "$rel/$name"}".lowercase()
        }

        /** Friendly label for a picked folder: "Music/Old", "SD card: Music". */
        fun labelOf(tree: Uri): String {
            val id = try {
                DocumentsContract.getTreeDocumentId(tree)
            } catch (e: Exception) {
                return tree.toString()
            }
            val colon = id.indexOf(':')
            if (colon < 0) return id
            val vol = id.substring(0, colon)
            val path = id.substring(colon + 1).ifEmpty { "(whole storage)" }
            return if (vol == "primary") path else "SD card: $path"
        }

        private fun hash(s: String): String = MessageDigest.getInstance("SHA-1")
            .digest(s.lowercase().toByteArray())
            .take(8).joinToString("") { "%02x".format(it) }
    }
}
