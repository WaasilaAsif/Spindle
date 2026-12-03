package io.github.waasilaasif.spindle

import android.content.ContentValues
import android.content.Context
import android.media.AudioFormat
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.util.Log
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Pulls the audio track out of a local video into public Music/Spindle/.
 *
 * Order of preference (the original video is never touched):
 *  1. AAC  → remux into .m4a (bit-for-bit copy, no quality loss)
 *  2. MP3  → raw frames into .mp3 (MP3 frames are self-contained)
 *  3. Opus → remux into .ogg (Android 10+)
 *  4. anything else, or if a copy fails → decode + encode to AAC 256 kbps
 *
 * Everything runs on Dispatchers.IO; progress is posted to Dart on the main
 * thread.
 */
class AudioExtractor(
    private val context: Context,
    private val flutter: ExtractorFlutterApi,
) : ExtractorHostApi {
    private val cancelled = ConcurrentHashMap<String, AtomicBoolean>()
    private val main = CoroutineScope(SupervisorJob() + Dispatchers.Main)

    private class Cancelled : Exception("Cancelled")

    private data class Output(val uri: Uri, val fileName: String, val file: File?)

    override suspend fun extract(jobId: String, videoUri: String, baseName: String): ExtractResultMsg =
        withContext(Dispatchers.IO) {
            val flag = AtomicBoolean(false)
            cancelled[jobId] = flag
            try {
                run(jobId, Uri.parse(videoUri), baseName, flag)
            } catch (e: Cancelled) {
                throw FlutterError("cancelled", "Cancelled")
            } catch (e: Exception) {
                Log.w(TAG, "Extraction failed", e)
                // Our own messages are written for people; others aren't.
                val msg = (e as? IllegalStateException)?.message
                    ?: "Couldn't extract the audio from this video."
                throw FlutterError("failed", msg)
            } finally {
                cancelled.remove(jobId)
            }
        }

    override fun cancel(jobId: String) {
        cancelled[jobId]?.set(true)
    }

    fun dispose() {
        cancelled.values.forEach { it.set(true) }
    }

    private fun run(jobId: String, video: Uri, baseName: String, stop: AtomicBoolean): ExtractResultMsg {
        val probe = MediaExtractor()
        val mime: String
        try {
            probe.setDataSource(context, video, null)
            val track = audioTrack(probe) ?: throw IllegalStateException("This video has no audio track.")
            mime = probe.getTrackFormat(track).getString(MediaFormat.KEY_MIME)!!
        } finally {
            probe.release()
        }

        val progress = Progress(jobId)
        val copyPlan: Triple<String, String, Int?>? = when {
            mime == MediaFormat.MIMETYPE_AUDIO_AAC ->
                Triple("m4a", "audio/mp4", MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
            mime == MediaFormat.MIMETYPE_AUDIO_MPEG -> Triple("mp3", "audio/mpeg", null)
            mime == MediaFormat.MIMETYPE_AUDIO_OPUS && Build.VERSION.SDK_INT >= 29 ->
                Triple("ogg", "audio/ogg", MediaMuxer.OutputFormat.MUXER_OUTPUT_OGG)
            else -> null
        }

        if (copyPlan != null) {
            val (ext, outMime, muxFormat) = copyPlan
            val out = createOutput(baseName, ext, outMime)
            try {
                withExtractor(video) { ex, track ->
                    if (muxFormat == null) copyRaw(ex, out.uri, stop, progress)
                    else remux(ex, track, out.uri, muxFormat, stop, progress)
                }
                return finish(out, copied = true, codec = mime)
            } catch (e: Cancelled) {
                discard(out)
                throw e
            } catch (e: Exception) {
                Log.w(TAG, "Copy failed, converting instead", e)
                discard(out)
            }
        }

        val out = createOutput(baseName, "m4a", "audio/mp4")
        try {
            withExtractor(video) { ex, track -> transcode(ex, track, out.uri, stop, progress) }
            return finish(out, copied = false, codec = mime)
        } catch (e: Exception) {
            discard(out)
            throw e
        }
    }

    // ---- copy paths ------------------------------------------------------

    private fun remux(
        ex: MediaExtractor, track: Int, out: Uri, muxFormat: Int,
        stop: AtomicBoolean, progress: Progress,
    ) {
        val format = ex.getTrackFormat(track)
        val duration = durationOf(format)
        context.contentResolver.openFileDescriptor(out, "rw")!!.use { pfd ->
            val muxer = MediaMuxer(pfd.fileDescriptor, muxFormat)
            try {
                val t = muxer.addTrack(format)
                muxer.start()
                val buf = ByteBuffer.allocateDirect(bufferSize(format))
                val info = MediaCodec.BufferInfo()
                var first = -1L
                while (true) {
                    if (stop.get()) throw Cancelled()
                    val n = ex.readSampleData(buf, 0)
                    if (n < 0) break
                    if (first < 0) first = ex.sampleTime
                    // Start the audio at zero even if it was offset in the video.
                    info.set(0, n, (ex.sampleTime - first).coerceAtLeast(0), MediaCodec.BUFFER_FLAG_KEY_FRAME)
                    muxer.writeSampleData(t, buf, info)
                    progress.report(ex.sampleTime, duration)
                    ex.advance()
                }
                muxer.stop()
            } finally {
                muxer.release()
            }
        }
    }

    private fun copyRaw(ex: MediaExtractor, out: Uri, stop: AtomicBoolean, progress: Progress) {
        val format = ex.getTrackFormat(ex.sampleTrackIndex.coerceAtLeast(0))
        val duration = durationOf(format)
        val buf = ByteBuffer.allocate(bufferSize(format))
        val bytes = ByteArray(buf.capacity())
        context.contentResolver.openOutputStream(out, "w")!!.use { os ->
            while (true) {
                if (stop.get()) throw Cancelled()
                val n = ex.readSampleData(buf, 0)
                if (n < 0) break
                buf.get(bytes, 0, n)
                buf.clear()
                os.write(bytes, 0, n)
                progress.report(ex.sampleTime, duration)
                ex.advance()
            }
        }
    }

    // ---- convert path ----------------------------------------------------

    /** Decode to PCM, (down)mix to at most stereo 16-bit, encode AAC-LC 256 kbps. */
    private fun transcode(
        ex: MediaExtractor, track: Int, out: Uri, stop: AtomicBoolean, progress: Progress,
    ) {
        val inFormat = ex.getTrackFormat(track)
        val duration = durationOf(inFormat)
        val decoder = MediaCodec.createDecoderByType(inFormat.getString(MediaFormat.KEY_MIME)!!)
        decoder.configure(inFormat, null, null, 0)
        decoder.start()

        var encoder: MediaCodec? = null
        var rate = 0
        var inChannels = 0
        var outChannels = 0
        var pcmFloat = false
        val pending = ArrayDeque<ByteArray>() // 16-bit PCM waiting for the encoder
        var pendingOffset = 0
        var framesQueued = 0L

        val pfd = context.contentResolver.openFileDescriptor(out, "rw")!!
        val muxer = MediaMuxer(pfd.fileDescriptor, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        var muxTrack = -1
        var muxStarted = false
        val info = MediaCodec.BufferInfo()

        var extractorDone = false
        var decoderDone = false
        var encoderInputDone = false
        var encoderDone = false

        try {
            while (!encoderDone) {
                if (stop.get()) throw Cancelled()

                // 1. Video file → decoder.
                if (!extractorDone) {
                    val i = decoder.dequeueInputBuffer(TIMEOUT_US)
                    if (i >= 0) {
                        val n = ex.readSampleData(decoder.getInputBuffer(i)!!, 0)
                        if (n < 0) {
                            decoder.queueInputBuffer(i, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                            extractorDone = true
                        } else {
                            decoder.queueInputBuffer(i, 0, n, ex.sampleTime, 0)
                            progress.report(ex.sampleTime, duration)
                            ex.advance()
                        }
                    }
                }

                // 2. Decoder → PCM queue (creates the encoder once the real
                //    sample rate and channel count are known).
                if (!decoderDone) {
                    val o = decoder.dequeueOutputBuffer(info, TIMEOUT_US)
                    if (o == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                        val f = decoder.outputFormat
                        rate = f.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                        inChannels = f.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                        outChannels = inChannels.coerceAtMost(2)
                        pcmFloat = f.containsKey(MediaFormat.KEY_PCM_ENCODING) &&
                            f.getInteger(MediaFormat.KEY_PCM_ENCODING) == AudioFormat.ENCODING_PCM_FLOAT
                        encoder = createEncoder(rate, outChannels)
                    } else if (o >= 0) {
                        if (info.size > 0) {
                            if (encoder == null) {
                                // Some decoders never send FORMAT_CHANGED.
                                rate = inFormat.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                                inChannels = inFormat.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                                outChannels = inChannels.coerceAtMost(2)
                                encoder = createEncoder(rate, outChannels)
                            }
                            val b = decoder.getOutputBuffer(o)!!
                            b.position(info.offset)
                            b.limit(info.offset + info.size)
                            pending.addLast(toStereo16(b, inChannels, pcmFloat))
                        }
                        decoder.releaseOutputBuffer(o, false)
                        if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) decoderDone = true
                    }
                }

                val enc = encoder ?: if (decoderDone) {
                    throw IllegalStateException("Couldn't decode this video's audio.")
                } else {
                    continue
                }

                // 3. PCM queue → encoder.
                if (!encoderInputDone && (pending.isNotEmpty() || decoderDone)) {
                    val i = enc.dequeueInputBuffer(TIMEOUT_US)
                    if (i >= 0) {
                        val buf = enc.getInputBuffer(i)!!
                        buf.clear()
                        val frameBytes = 2 * outChannels
                        var written = 0
                        while (pending.isNotEmpty() && buf.remaining() >= frameBytes) {
                            val head = pending.first()
                            val n = minOf(head.size - pendingOffset, buf.remaining() / frameBytes * frameBytes)
                            buf.put(head, pendingOffset, n)
                            written += n
                            pendingOffset += n
                            if (pendingOffset >= head.size) {
                                pending.removeFirst()
                                pendingOffset = 0
                            }
                        }
                        val pts = framesQueued * 1_000_000L / rate
                        framesQueued += written / frameBytes
                        if (written == 0 && decoderDone && pending.isEmpty()) {
                            enc.queueInputBuffer(i, 0, 0, pts, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                            encoderInputDone = true
                        } else {
                            enc.queueInputBuffer(i, 0, written, pts, 0)
                        }
                    }
                }

                // 4. Encoder → .m4a.
                val o = enc.dequeueOutputBuffer(info, TIMEOUT_US)
                if (o == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                    muxTrack = muxer.addTrack(enc.outputFormat)
                    muxer.start()
                    muxStarted = true
                } else if (o >= 0) {
                    val isConfig = info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG != 0
                    if (!isConfig && info.size > 0 && muxStarted) {
                        val b = enc.getOutputBuffer(o)!!
                        b.position(info.offset)
                        b.limit(info.offset + info.size)
                        muxer.writeSampleData(muxTrack, b, info)
                    }
                    enc.releaseOutputBuffer(o, false)
                    if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) encoderDone = true
                }
            }
            muxer.stop()
        } finally {
            runCatching { decoder.stop() }
            decoder.release()
            encoder?.let { runCatching { it.stop() }; it.release() }
            runCatching { muxer.release() }
            pfd.close()
        }
    }

    private fun createEncoder(rate: Int, channels: Int): MediaCodec {
        val f = MediaFormat.createAudioFormat(MediaFormat.MIMETYPE_AUDIO_AAC, rate, channels).apply {
            setInteger(MediaFormat.KEY_AAC_PROFILE, MediaCodecInfo.CodecProfileLevel.AACObjectLC)
            setInteger(MediaFormat.KEY_BIT_RATE, AAC_BITRATE)
            setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, 64 * 1024)
        }
        return MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC).apply {
            configure(f, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
            start()
        }
    }

    /**
     * Decoder output → interleaved 16-bit PCM with at most two channels.
     * Surround (5.1 order FL FR FC LFE BL BR) folds centre and rears into L/R.
     */
    private fun toStereo16(b: ByteBuffer, channels: Int, isFloat: Boolean): ByteArray {
        b.order(ByteOrder.nativeOrder())
        val samples = if (isFloat) b.remaining() / 4 else b.remaining() / 2
        val read: (Int) -> Float = if (isFloat) {
            val fb = b.slice().order(ByteOrder.nativeOrder()).asFloatBuffer()
            { i -> fb.get(i) }
        } else {
            val sb = b.slice().order(ByteOrder.nativeOrder()).asShortBuffer()
            { i -> sb.get(i) / 32768f }
        }
        val frames = samples / channels
        val outCh = channels.coerceAtMost(2)
        val out = ByteBuffer.allocate(frames * outCh * 2).order(ByteOrder.nativeOrder())
        fun put(v: Float) = out.putShort((v.coerceIn(-1f, 1f) * 32767f).toInt().toShort())
        for (fr in 0 until frames) {
            val base = fr * channels
            when {
                channels <= 2 -> for (c in 0 until channels) put(read(base + c))
                else -> {
                    val c = if (channels > 2) read(base + 2) * 0.707f else 0f
                    val bl = if (channels > 4) read(base + 4) * 0.707f else 0f
                    val br = if (channels > 5) read(base + 5) * 0.707f else 0f
                    put((read(base) + c + bl) * 0.6f)
                    put((read(base + 1) + c + br) * 0.6f)
                }
            }
        }
        return out.array()
    }

    // ---- output file -----------------------------------------------------

    private fun createOutput(baseName: String, ext: String, mime: String): Output {
        val resolver = context.contentResolver
        if (Build.VERSION.SDK_INT >= 29) {
            val values = ContentValues().apply {
                put(MediaStore.Audio.Media.DISPLAY_NAME, "$baseName.$ext")
                put(MediaStore.Audio.Media.MIME_TYPE, mime)
                put(MediaStore.Audio.Media.TITLE, baseName)
                put(MediaStore.Audio.Media.IS_MUSIC, 1)
                put(MediaStore.Audio.Media.RELATIVE_PATH, "${Environment.DIRECTORY_MUSIC}/$FOLDER/")
                put(MediaStore.Audio.Media.IS_PENDING, 1) // hidden until finished
            }
            val collection = MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
            val uri = resolver.insert(collection, values)
                ?: throw IllegalStateException("Couldn't create a file in Music/$FOLDER.")
            // Android renames duplicates ("Song (1).m4a"); read back the real name.
            val name = resolver.query(uri, arrayOf(MediaStore.Audio.Media.DISPLAY_NAME), null, null, null)
                ?.use { if (it.moveToFirst()) it.getString(0) else null } ?: "$baseName.$ext"
            return Output(uri, name, null)
        }
        // Android 8–9: a real file path plus WRITE_EXTERNAL_STORAGE.
        @Suppress("DEPRECATION")
        val dir = File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_MUSIC), FOLDER)
        dir.mkdirs()
        var file = File(dir, "$baseName.$ext")
        var n = 1
        while (file.exists()) file = File(dir, "$baseName (${n++}).$ext")
        file.createNewFile()
        return Output(Uri.fromFile(file), file.name, file)
    }

    private fun finish(out: Output, copied: Boolean, codec: String): ExtractResultMsg {
        var uri = out.uri
        if (out.file == null) {
            val values = ContentValues().apply { put(MediaStore.Audio.Media.IS_PENDING, 0) }
            context.contentResolver.update(out.uri, values, null, null)
        } else {
            MediaScannerConnection.scanFile(context, arrayOf(out.file.absolutePath), null, null)
            uri = Uri.fromFile(out.file)
        }
        return ExtractResultMsg(
            uri = uri.toString(),
            fileName = out.fileName,
            folder = "${Environment.DIRECTORY_MUSIC}/$FOLDER",
            copied = copied,
            codec = codec,
        )
    }

    private fun discard(out: Output) {
        runCatching {
            if (out.file != null) out.file.delete()
            else context.contentResolver.delete(out.uri, null, null)
        }
    }

    // ---- helpers ---------------------------------------------------------

    private fun <T> withExtractor(video: Uri, block: (MediaExtractor, Int) -> T): T {
        val ex = MediaExtractor()
        try {
            ex.setDataSource(context, video, null)
            val track = audioTrack(ex) ?: throw IllegalStateException("This video has no audio track.")
            ex.selectTrack(track)
            return block(ex, track)
        } finally {
            ex.release()
        }
    }

    private fun audioTrack(ex: MediaExtractor): Int? = (0 until ex.trackCount).firstOrNull {
        ex.getTrackFormat(it).getString(MediaFormat.KEY_MIME)?.startsWith("audio/") == true
    }

    private fun durationOf(f: MediaFormat): Long =
        if (f.containsKey(MediaFormat.KEY_DURATION)) f.getLong(MediaFormat.KEY_DURATION) else 0L

    private fun bufferSize(f: MediaFormat): Int =
        if (f.containsKey(MediaFormat.KEY_MAX_INPUT_SIZE)) {
            f.getInteger(MediaFormat.KEY_MAX_INPUT_SIZE).coerceAtLeast(64 * 1024)
        } else {
            1024 * 1024
        }

    /** Sends progress to Dart at most once per percent. */
    private inner class Progress(private val jobId: String) {
        private var lastPercent = -1

        fun report(timeUs: Long, durationUs: Long) {
            if (durationUs <= 0) return
            val pct = (timeUs * 100 / durationUs).toInt().coerceIn(0, 100)
            if (pct == lastPercent) return
            lastPercent = pct
            main.launch { runCatching { flutter.onProgress(jobId, pct / 100.0) } }
        }
    }

    companion object {
        private const val TAG = "SpindleExtract"
        private const val FOLDER = "Spindle"
        private const val AAC_BITRATE = 256_000
        private const val TIMEOUT_US = 10_000L
    }
}
