package io.github.waasilaasif.spindle

import android.content.Context
import android.media.AudioDeviceCallback
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.media.audiofx.EnvironmentalReverb
import android.media.audiofx.Virtualizer
import android.util.Log

/**
 * 3D surround (Virtualizer) and room ambience (EnvironmentalReverb) on the
 * players' audio sessions. An `object` (singleton) so the effects outlive the
 * activity while music keeps playing in the background service.
 *
 * Why not PresetReverb / plain Virtualizer: on many phones the stock
 * virtualizer switches itself off on the loudspeaker (it is tuned for
 * headphones), and the preset reverbs are very subtle as insert effects. So we
 * force a virtualization mode that matches the current output, and drive the
 * reverb with explicit, clearly audible room parameters.
 */
object SpatialEffects : EffectsHostApi {
    private const val TAG = "SpindleEffects"

    private class Chain(val virtualizer: Virtualizer?, val reverb: EnvironmentalReverb?)

    private val chains = HashMap<Int, Chain>()
    private var audio: AudioManager? = null

    private var last: Triple<List<Long>, Long, Long>? = null

    fun init(context: Context) {
        if (audio != null) return
        val am = context.getSystemService(AudioManager::class.java) ?: return
        audio = am
        // Headphones in/out changes which virtualization mode fits.
        am.registerAudioDeviceCallback(object : AudioDeviceCallback() {
            override fun onAudioDevicesAdded(added: Array<out AudioDeviceInfo>?) = reapply()
            override fun onAudioDevicesRemoved(removed: Array<out AudioDeviceInfo>?) = reapply()
        }, null)
    }

    private fun reapply() {
        val (ids, surround, room) = last ?: return
        apply(ids, surround, room)
    }

    /** Room parameters (millibels / milliseconds), index = Room id 1–6. */
    private data class RoomSpec(
        val decayMs: Int,
        val reverbLevel: Short,
        val reflections: Short,
        val delayMs: Int,
        val hfRatio: Short = 800,
        val diffusion: Short = 1000,
    )

    private val rooms = mapOf(
        1L to RoomSpec(decayMs = 700, reverbLevel = -600, reflections = -300, delayMs = 8),
        2L to RoomSpec(decayMs = 1200, reverbLevel = -300, reflections = -200, delayMs = 12),
        3L to RoomSpec(decayMs = 1900, reverbLevel = -100, reflections = -200, delayMs = 20),
        4L to RoomSpec(decayMs = 2800, reverbLevel = 200, reflections = -400, delayMs = 30),
        5L to RoomSpec(decayMs = 4200, reverbLevel = 400, reflections = -500, delayMs = 40),
        6L to RoomSpec(decayMs = 2000, reverbLevel = 300, reflections = 0, delayMs = 5, hfRatio = 1500),
    )

    @Synchronized
    override fun apply(sessionIds: List<Long>, surround: Long, room: Long): EffectsSupportMsg {
        last = Triple(sessionIds, surround, room)
        val wanted = sessionIds.map { it.toInt() }.filter { it != 0 }.toSet()
        // Release sessions that are gone (old player, app stopped).
        for (id in chains.keys - wanted) chains.remove(id)?.release()
        for (id in wanted) {
            if (id !in chains) chains[id] = Chain(createVirtualizer(id), createReverb(id))
        }
        var surroundOk = false
        var roomOk = false
        val mode = if (headphonesConnected()) {
            Virtualizer.VIRTUALIZATION_MODE_BINAURAL
        } else {
            Virtualizer.VIRTUALIZATION_MODE_TRANSAURAL
        }
        for (chain in chains.values) {
            chain.virtualizer?.let { v ->
                runCatching {
                    if (surround > 0 && v.strengthSupported) {
                        v.setStrength(surround.coerceIn(0L, 1000L).toInt().toShort())
                    }
                    v.enabled = surround > 0
                    // Without this the stock effect often stays silent on the
                    // speaker. Returns false where the phone can't do it.
                    val forced = surround > 0 && v.forceVirtualizationMode(mode)
                    if (surround == 0L) v.forceVirtualizationMode(Virtualizer.VIRTUALIZATION_MODE_AUTO)
                    surroundOk = surround == 0L || forced ||
                        v.virtualizationMode != Virtualizer.VIRTUALIZATION_MODE_OFF
                }.onFailure { Log.w(TAG, "virtualizer", it) }
            }
            chain.reverb?.let { r ->
                roomOk = true
                runCatching {
                    val spec = rooms[room]
                    if (spec != null) configure(r, spec)
                    r.enabled = spec != null
                }.onFailure { Log.w(TAG, "reverb", it) }
            }
        }
        // With no session yet, report support optimistically; the UI asks
        // again once a song has loaded.
        if (chains.isEmpty()) return EffectsSupportMsg(surround = true, room = true)
        return EffectsSupportMsg(surroundOk, roomOk)
    }

    /** Each setter on its own: phones reject out-of-range values differently. */
    private fun configure(r: EnvironmentalReverb, s: RoomSpec) {
        fun set(name: String, block: () -> Unit) =
            runCatching(block).onFailure { Log.w(TAG, "reverb $name", it) }
        set("room") { r.roomLevel = 0 }
        set("roomHF") { r.roomHFLevel = -300 }
        set("decay") { r.decayTime = s.decayMs }
        set("hfRatio") { r.decayHFRatio = s.hfRatio }
        set("reflections") { r.reflectionsLevel = s.reflections }
        set("reflDelay") { r.reflectionsDelay = s.delayMs }
        set("level") { r.reverbLevel = s.reverbLevel }
        set("delay") { r.reverbDelay = s.delayMs }
        set("diffusion") { r.diffusion = s.diffusion }
        set("density") { r.density = 1000 }
    }

    private fun headphonesConnected(): Boolean {
        val devices = audio?.getDevices(AudioManager.GET_DEVICES_OUTPUTS) ?: return false
        return devices.any {
            it.type in setOf(
                AudioDeviceInfo.TYPE_WIRED_HEADPHONES,
                AudioDeviceInfo.TYPE_WIRED_HEADSET,
                AudioDeviceInfo.TYPE_BLUETOOTH_A2DP,
                AudioDeviceInfo.TYPE_USB_HEADSET,
                AudioDeviceInfo.TYPE_BLE_HEADSET,
            )
        }
    }

    private fun createVirtualizer(session: Int): Virtualizer? = try {
        Virtualizer(0, session)
    } catch (e: Exception) {
        Log.w(TAG, "Virtualizer not available", e)
        null
    }

    private fun createReverb(session: Int): EnvironmentalReverb? = try {
        EnvironmentalReverb(0, session)
    } catch (e: Exception) {
        Log.w(TAG, "EnvironmentalReverb not available", e)
        null
    }

    private fun Chain.release() {
        runCatching { virtualizer?.release() }
        runCatching { reverb?.release() }
    }
}
