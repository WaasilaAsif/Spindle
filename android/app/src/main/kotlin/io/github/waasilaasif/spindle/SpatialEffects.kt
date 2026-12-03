package io.github.waasilaasif.spindle

import android.media.audiofx.PresetReverb
import android.media.audiofx.Virtualizer
import android.util.Log

/**
 * 3D surround (Virtualizer) and room ambience (PresetReverb) on the players'
 * audio sessions. An `object` (singleton) so the effects outlive the
 * activity while music keeps playing in the background service.
 *
 * Both are standard Android effects, but support varies by phone: surround
 * usually only works on headphones, and some phones ignore reverb on a
 * player's own session. [apply] reports what could be created.
 */
object SpatialEffects : EffectsHostApi {
    private const val TAG = "SpindleEffects"

    private class Chain(val virtualizer: Virtualizer?, val reverb: PresetReverb?)

    private val chains = HashMap<Int, Chain>()

    @Synchronized
    override fun apply(sessionIds: List<Long>, surround: Long, room: Long): EffectsSupportMsg {
        val wanted = sessionIds.map { it.toInt() }.filter { it != 0 }.toSet()
        // Release sessions that are gone (old player, app stopped).
        for (id in chains.keys - wanted) chains.remove(id)?.release()
        for (id in wanted) {
            if (id !in chains) chains[id] = Chain(createVirtualizer(id), createReverb(id))
        }
        var surroundOk = false
        var roomOk = false
        for (chain in chains.values) {
            chain.virtualizer?.let { v ->
                surroundOk = true
                runCatching {
                    if (surround > 0 && v.strengthSupported) {
                        v.setStrength(surround.coerceIn(0L, 1000L).toInt().toShort())
                    }
                    v.enabled = surround > 0
                }.onFailure { Log.w(TAG, "virtualizer", it) }
            }
            chain.reverb?.let { r ->
                roomOk = true
                runCatching {
                    if (room in 1L..6L) r.preset = room.toInt().toShort()
                    r.enabled = room in 1L..6L
                }.onFailure { Log.w(TAG, "reverb", it) }
            }
        }
        // With no session yet, report support optimistically; the UI asks
        // again once a song has loaded.
        if (chains.isEmpty()) return EffectsSupportMsg(surround = true, room = true)
        return EffectsSupportMsg(surroundOk, roomOk)
    }

    private fun createVirtualizer(session: Int): Virtualizer? = try {
        Virtualizer(0, session)
    } catch (e: Exception) {
        Log.w(TAG, "Virtualizer not available", e)
        null
    }

    private fun createReverb(session: Int): PresetReverb? = try {
        PresetReverb(0, session)
    } catch (e: Exception) {
        Log.w(TAG, "PresetReverb not available", e)
        null
    }

    private fun Chain.release() {
        runCatching { virtualizer?.release() }
        runCatching { reverb?.release() }
    }
}
