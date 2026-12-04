import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../domain/library/playlist_logic.dart';
import '../domain/player/equalizer.dart';
import '../domain/player/sound.dart';
import '../domain/player/queue_snapshot.dart';
import '../platform/library_api.g.dart';

/// The one object that owns playback. audio_service runs it behind an Android
/// foreground service (type mediaPlayback) + MediaSession, so the notification,
/// lock screen, Bluetooth/headset buttons, Android Auto and our own UI all
/// send commands here and all observe the same state.
///
/// just_audio (ExoPlayer underneath) does the actual decoding. Its playlist
/// preloads the next track, which is what makes playback gapless.
///
/// Dart note: `with QueueHandler, SeekHandler` are mixins — reusable method
/// bundles copied into this class (like Java default interface methods, but
/// they can also hold state).
class SpindleAudioHandler extends BaseAudioHandler
    with QueueHandler, SeekHandler {
  SpindleAudioHandler({
    required this.artwork,
    required this.onSnapshot,
    required this.onPlayed,
    required this.onListened,
  }) {
    _init();
  }

  final ArtworkHostApi artwork;
  final Future<void> Function(QueueSnapshot) onSnapshot;

  /// Called once per track play that counts (see countsAsPlay).
  final Future<void> Function(String trackId) onPlayed;

  /// One listening session finished: (trackId, startedAtMs, listenedMs).
  final Future<void> Function(String, int, int) onListened;

  // Listening-session bookkeeping for Rewind.
  String? _sessionTrack;
  int _sessionStartMs = 0;
  int _sessionListenedMs = 0;
  DateTime? _playingSince;

  /// Active sleep timer, or null. The UI listens to this.
  final sleepTimer = ValueNotifier<SleepTimer?>(null);
  Timer? _sleep;
  bool _counted = false;

  /// System equalizer, attached to the player's audio session. Its bands
  /// are only known once a song has been loaded (see [eqBands]).
  final equalizer = AndroidEqualizer();

  late final _player = AudioPlayer(
    maxSkipsOnError: 3,
    audioPipeline: AudioPipeline(androidAudioEffects: [equalizer]),
  );
  EqState _eq = const EqState();

  /// The device's bands and range; completes after the first song loads.
  Future<AndroidEqualizerParameters> get eqBands => equalizer.parameters;

  /// Applies [s] now, or as soon as the bands are known — on the main
  /// player and on the crossfade player, so a fading-out tail sounds the same.
  Future<void> applyEq(EqState s) async {
    _eq = s;
    unawaited(_applyEqTo(_faderEq, s));
    await _applyEqTo(equalizer, s);
  }

  Future<void> _applyEqTo(AndroidEqualizer eq, EqState s) async {
    await eq.setEnabled(s.enabled);
    final p = await eq.parameters;
    if (!identical(_eq, s)) return; // a newer setting arrived meanwhile
    final gains = s.gains(
      [for (final b in p.bands) b.centerFrequency],
      p.minDecibels,
      p.maxDecibels,
    );
    for (var i = 0; i < p.bands.length; i++) {
      await p.bands[i].setGain(gains[i]);
    }
  }

  Timer? _saveTimer;
  Stopwatch? _ttfa; // time-to-first-audio measurement

  // ------------------------------------------------ crossfade + 3D / 4D
  //
  // Crossfade keeps all queue logic on [_player]: near the end of a song a
  // second player ([_fader]) takes over the rest of that song and fades it
  // out, while [_player] moves on to the next song and fades in. With
  // crossfade off, [_fader] is never used and playback stays gapless.

  final _faderEq = AndroidEqualizer();
  late final _fader = AudioPlayer(
    // The main player owns audio focus; the fader just plays along.
    handleInterruptions: false,
    handleAudioSessionActivation: false,
    audioPipeline: AudioPipeline(androidAudioEffects: [_faderEq]),
  );
  final _effects = EffectsHostApi();
  SoundState _sound = const SoundState();
  bool _fading = false;
  Timer? _ramp;

  /// What this phone supports (null until known); the Sound screen shows it.
  final effectsSupport = ValueNotifier<EffectsSupportMsg?>(null);

  /// Crossfade length and 3D / 4D effects.
  Future<void> applySound(SoundState s) async {
    _sound = s;
    if (s.crossfadeSec == 0) _cancelFade();
    await _applyEffects();
  }

  Future<void> _applyEffects() async {
    final ids = [
      _player.androidAudioSessionId,
      _fader.androidAudioSessionId,
    ].whereType<int>().toList();
    try {
      effectsSupport.value = await _effects.apply(
        ids,
        _sound.surround,
        _sound.room.id,
      );
    } catch (e) {
      // UI engine gone (app closed, music playing on): effects already set
      // keep running natively; the next app start re-applies.
      debugPrint('[spindle] effects: $e');
    }
  }

  /// Queue index the fader has been loaded for, ahead of the crossfade.
  int? _preparedFor;
  bool _preparing = false;

  /// Called every 200 ms: loads the fader a few seconds early, then starts
  /// the crossfade when the song is close enough to its end.
  Future<void> _checkCrossfade() async {
    if (_sound.crossfadeSec == 0 || _fading || !_player.playing) return;
    final len = _player.duration;
    final i = _player.currentIndex;
    if (len == null ||
        i == null ||
        _player.loopMode == LoopMode.one ||
        !_player.hasNext) {
      return;
    }
    final fade = crossfadeFor(_sound.crossfadeSec, len);
    final left = len - _player.position;
    if (fade < const Duration(milliseconds: 800)) return;
    if (left < const Duration(milliseconds: 400)) return;
    // Decoding a file takes a moment; do it before it matters.
    if (left <= fade + const Duration(seconds: 4) && _preparedFor != i) {
      await _prepareFader(i, len - fade);
      return;
    }
    if (left > fade || _preparedFor != i) return;
    await _crossfade(fade);
  }

  Future<void> _prepareFader(int i, Duration at) async {
    final q = queue.value;
    if (_preparing || i >= q.length) return;
    _preparing = true;
    try {
      await _fader.setVolume(0);
      await _fader.setAudioSource(_source(q[i]), initialPosition: at);
      _preparedFor = i;
    } catch (e) {
      debugPrint('[spindle] fader prepare failed: $e');
    } finally {
      _preparing = false;
    }
  }

  /// Hands the end of this song to the (silent, already loaded) fader,
  /// lines it up with the main player, swaps volumes over 80 ms so any tiny
  /// offset can't be heard, then moves the main player to the next song and
  /// fades between the two.
  Future<void> _crossfade(Duration fade) async {
    _fading = true;
    try {
      await _fader.seek(_player.position);
      unawaited(_fader.play());
      await _fader.playerStateStream
          .firstWhere(
            (s) => s.playing && s.processingState == ProcessingState.ready,
          )
          .timeout(const Duration(seconds: 1));
      // Still silent: nudge it into line with what's audible now.
      for (var tries = 0; tries < 2; tries++) {
        await Future<void>.delayed(const Duration(milliseconds: 120));
        if (!_fading) return;
        final drift = _fader.position - _player.position;
        if (drift.inMilliseconds.abs() <= 25) break;
        await _fader.seek(_player.position + const Duration(milliseconds: 40));
      }
      if (!_fading) return;
      // Tiny swap: same audio on both, so this is inaudible.
      for (var step = 1; step <= 4; step++) {
        await _fader.setVolume(step / 4);
        await _player.setVolume(1 - step / 4);
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      await _player.seekToNext();
      if (!_fading) return; // cancelled meanwhile
      final clock = Stopwatch()..start();
      _ramp = Timer.periodic(const Duration(milliseconds: 50), (_) {
        final k = clock.elapsedMilliseconds / fade.inMilliseconds;
        final (inV, outV) = crossfadeVolumes(k);
        _player.setVolume(inV);
        _fader.setVolume(outV);
        if (k >= 1) _cancelFade();
      });
    } catch (e) {
      debugPrint('[spindle] crossfade failed: $e');
      _cancelFade();
    }
  }

  /// Ends any crossfade at once: the fading tail stops, the main player is
  /// at full volume. Called on pause, seek, skip and stop.
  void _cancelFade() {
    _ramp?.cancel();
    _ramp = null;
    _preparedFor = null; // the loaded tail may no longer be the right one
    if (!_fading) {
      _fader.stop();
      return;
    }
    _fading = false;
    _player.setVolume(1);
    _fader.stop();
  }

  Stream<Duration> get positionStream => _player.positionStream;
  Duration get position => _player.position;
  bool get shuffleEnabled => _player.shuffleModeEnabled;

  Future<void> _init() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());
    // Headphones unplugged / Bluetooth disconnected → pause (never resume
    // automatically on reconnect, per the owner's choice).
    session.becomingNoisyEventStream.listen((_) => pause());
    // Calls and other apps taking audio focus are handled by just_audio
    // (handleInterruptions: pause, duck, resume after a transient loss).

    _player.playbackEventStream.listen(
      _broadcast,
      onError: (Object e) {
        debugPrint('[spindle] playback error: $e');
      },
    );
    _player.playingStream.listen((playing) {
      _broadcast();
      // Only time spent actually playing counts.
      if (playing) {
        _playingSince ??= DateTime.now();
      } else {
        _accrue();
      }
    });
    _player.shuffleModeEnabledStream.listen((_) => _broadcast());

    // Effects follow the players' audio sessions (new ones on each start).
    _player.androidAudioSessionIdStream.listen((_) => _applyEffects());
    _fader.androidAudioSessionIdStream.listen((_) => _applyEffects());
    _player.playingStream.listen((playing) {
      if (!playing) _cancelFade(); // paused, lost focus, unplugged…
    });
    Timer.periodic(const Duration(milliseconds: 200), (_) => _checkCrossfade());
    _player.loopModeStream.listen((_) => _broadcast());

    _player.sequenceStream.listen((seq) {
      queue.add([for (final s in seq) s.tag as MediaItem]);
    });
    _player.currentIndexStream.listen((i) {
      _counted = false;
      if (sleepTimer.value?.endOfTrack == true &&
          _lastIndex != null &&
          i != _lastIndex) {
        _player.pause();
        cancelSleepTimer();
      }
      _lastIndex = i;
      final q = queue.value;
      _endSession();
      if (i == null || i >= q.length) return;
      _startSession(q[i].id);
      mediaItem.add(q[i]);
      _attachArt(i, q[i]);
      _save();
    });

    // Persist position every few seconds while playing so a kill (or a
    // Samsung "deep sleep") loses at most that much.
    _saveTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (_player.playing) _save();
    });

    _player.positionStream.listen((pos) {
      final item = mediaItem.value;
      if (_counted || item == null) return;
      if (countsAsPlay(pos, item.duration ?? Duration.zero)) {
        _counted = true;
        onPlayed(item.id);
      }
    });

    _player.playerStateStream.listen((s) {
      if (s.processingState == ProcessingState.completed &&
          sleepTimer.value?.endOfTrack == true) {
        cancelSleepTimer();
      }
      final sw = _ttfa;
      if (sw != null &&
          s.playing &&
          s.processingState == ProcessingState.ready) {
        _ttfa = null;
        debugPrint('[perf] time-to-first-audio ${sw.elapsedMilliseconds}ms');
      }
    });
  }

  // ------------------------------------------------------------ commands

  /// Replace the queue and start playing at [index].
  Future<void> playItems(List<MediaItem> items, int index) async {
    _cancelFade();
    _ttfa = Stopwatch()..start();
    await _player.setAudioSources(
      [for (final m in items) _source(m)],
      initialIndex: index,
      initialPosition: Duration.zero,
    );
    if (_player.shuffleModeEnabled) await _player.shuffle();
    unawaited(_player.play());
  }

  /// Load the last session without starting playback.
  Future<void> restore(List<MediaItem> items, QueueSnapshot snap) async {
    if (items.isEmpty) return;
    await _player.setLoopMode(_loop(snap.repeat));
    await _player.setAudioSources(
      [for (final m in items) _source(m)],
      initialIndex: snap.index,
      initialPosition: Duration(milliseconds: snap.positionMs),
    );
    if (snap.shuffle) {
      await _player.setShuffleModeEnabled(true);
      await _player.shuffle();
    }
  }

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() async {
    _cancelFade();
    await _player.pause();
    await _save();
  }

  @override
  Future<void> stop() async {
    _cancelFade();
    _endSession();
    await _save();
    await _player.stop();
    await super.stop(); // removes the notification, stops the service
  }

  /// Mini player swiped away: stop and forget this queue (also the saved
  /// copy, so it isn't restored on the next launch). Hides the mini player.
  Future<void> dismiss() async {
    _cancelFade();
    _endSession();
    cancelSleepTimer();
    queue.add(const []); // first, so the index listener ignores the clear
    mediaItem.add(null);
    await _player.stop();
    await _player.clearAudioSources();
    await onSnapshot(QueueSnapshot.empty);
    await super.stop(); // removes the notification, stops the service
  }

  @override
  Future<void> seek(Duration position) {
    _cancelFade();
    return _player.seek(position);
  }

  @override
  Future<void> skipToNext() {
    _cancelFade();
    return _player.seekToNext();
  }

  @override
  Future<void> skipToPrevious() async {
    _cancelFade();
    if (shouldRestartInsteadOfPrevious(_player.position) ||
        !_player.hasPrevious) {
      await _player.seek(Duration.zero);
    } else {
      await _player.seekToPrevious();
    }
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    _cancelFade();
    await _player.seek(Duration.zero, index: index);
    if (!_player.playing) unawaited(_player.play());
  }

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode shuffleMode) async {
    final on = shuffleMode != AudioServiceShuffleMode.none;
    if (on) await _player.shuffle(); // fresh order, current track first
    await _player.setShuffleModeEnabled(on);
    await _save();
  }

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) async {
    await _player.setLoopMode(switch (repeatMode) {
      AudioServiceRepeatMode.none => LoopMode.off,
      AudioServiceRepeatMode.one => LoopMode.one,
      _ => LoopMode.all,
    });
    await _save();
  }

  /// Insert right after the current track.
  Future<void> playNext(MediaItem item) async {
    if (queue.value.isEmpty) return playItems([item], 0);
    final at = (_player.currentIndex ?? -1) + 1;
    await _player.insertAudioSource(at, _source(item));
  }

  @override
  Future<void> addQueueItem(MediaItem mediaItem) async {
    if (queue.value.isEmpty) return playItems([mediaItem], 0);
    await _player.addAudioSource(_source(mediaItem));
  }

  @override
  Future<void> removeQueueItemAt(int index) async {
    await _player.removeAudioSourceAt(index);
    if (queue.value.isEmpty) await stop();
  }

  Future<void> moveQueueItem(int from, int to) =>
      _player.moveAudioSource(from, to);

  // ------------------------------------------------- listening sessions

  void _accrue() {
    final since = _playingSince;
    if (since == null) return;
    _sessionListenedMs += DateTime.now().difference(since).inMilliseconds;
    _playingSince = null;
  }

  void _startSession(String trackId) {
    _sessionTrack = trackId;
    _sessionStartMs = DateTime.now().millisecondsSinceEpoch;
    _sessionListenedMs = 0;
    if (_player.playing) _playingSince = DateTime.now();
  }

  /// Records the session if it lasted ≥ 5 s (shorter = a skip, not
  /// interesting for stats).
  void _endSession() {
    _accrue();
    final id = _sessionTrack;
    if (id != null && _sessionListenedMs >= 5000) {
      onListened(id, _sessionStartMs, _sessionListenedMs);
    }
    _sessionTrack = null;
    _sessionListenedMs = 0;
    if (_player.playing) _playingSince = DateTime.now();
  }

  // ---------------------------------------------------------- sleep timer

  int? _lastIndex;

  /// Pause after [after], fading out over the last 10 s; or, with
  /// [endOfTrack], when the current song finishes.
  void setSleepTimer({Duration? after, bool endOfTrack = false}) {
    cancelSleepTimer();
    if (endOfTrack) {
      sleepTimer.value = const SleepTimer(endOfTrack: true);
      return;
    }
    if (after == null) return;
    final at = DateTime.now().add(after);
    sleepTimer.value = SleepTimer(at: at);
    _sleep = Timer(after, _fadeOutAndPause);
  }

  void cancelSleepTimer() {
    _sleep?.cancel();
    _sleep = null;
    sleepTimer.value = null;
    _player.setVolume(1);
  }

  Future<void> _fadeOutAndPause() async {
    const steps = 20;
    for (var i = steps; i >= 0; i--) {
      if (sleepTimer.value == null) return; // cancelled mid-fade
      await _player.setVolume(i / steps);
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    await pause();
    cancelSleepTimer(); // also restores volume for next time
  }

  // ------------------------------------------------------------- helpers

  AudioSource _source(MediaItem m) =>
      AudioSource.uri(Uri.parse(m.extras!['uri'] as String), tag: m);

  static LoopMode _loop(RepeatMode r) => switch (r) {
    RepeatMode.off => LoopMode.off,
    RepeatMode.all => LoopMode.all,
    RepeatMode.one => LoopMode.one,
  };

  /// Fetch a 600 px cover for the notification / lock screen.
  Future<void> _attachArt(int index, MediaItem item) async {
    if (item.artUri != null) return;
    final custom = item.extras!['art'] as String?;
    if (custom != null) {
      if (mediaItem.value?.id == item.id) {
        mediaItem.add(item.copyWith(artUri: Uri.file(custom)));
      }
      return;
    }
    final path = await artwork
        .artworkFor(
          item.extras!['uri'] as String,
          item.extras!['albumSourceId'] as String,
          600,
        )
        .catchError((_) => null);
    if (path == null) return;
    final withArt = item.copyWith(artUri: Uri.file(path));
    if (mediaItem.value?.id == item.id) mediaItem.add(withArt);
  }

  Future<void> _save() async {
    final q = queue.value;
    if (q.isEmpty) return;
    await onSnapshot(
      QueueSnapshot(
        trackIds: [for (final m in q) m.id],
        index: _player.currentIndex ?? 0,
        positionMs: _player.position.inMilliseconds,
        shuffle: _player.shuffleModeEnabled,
        repeat: switch (_player.loopMode) {
          LoopMode.off => RepeatMode.off,
          LoopMode.all => RepeatMode.all,
          LoopMode.one => RepeatMode.one,
        },
      ),
    );
  }

  void _broadcast([PlaybackEvent? _]) {
    final playing = _player.playing;
    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          MediaControl.skipToPrevious,
          playing ? MediaControl.pause : MediaControl.play,
          MediaControl.skipToNext,
          MediaControl.stop, // ✕ dismisses the notification while paused
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: const {
          ProcessingState.idle: AudioProcessingState.idle,
          ProcessingState.loading: AudioProcessingState.loading,
          ProcessingState.buffering: AudioProcessingState.buffering,
          ProcessingState.ready: AudioProcessingState.ready,
          ProcessingState.completed: AudioProcessingState.completed,
        }[_player.processingState]!,
        playing: playing,
        updatePosition: _player.position,
        bufferedPosition: _player.bufferedPosition,
        speed: _player.speed,
        queueIndex: _player.currentIndex,
        shuffleMode: _player.shuffleModeEnabled
            ? AudioServiceShuffleMode.all
            : AudioServiceShuffleMode.none,
        repeatMode: switch (_player.loopMode) {
          LoopMode.off => AudioServiceRepeatMode.none,
          LoopMode.one => AudioServiceRepeatMode.one,
          LoopMode.all => AudioServiceRepeatMode.all,
        },
      ),
    );
  }

  Future<void> dispose() async {
    _saveTimer?.cancel();
    _sleep?.cancel();
    await _player.dispose();
  }
}

/// Either a wall-clock deadline or "stop after this song".
@immutable
class SleepTimer {
  const SleepTimer({this.at, this.endOfTrack = false});
  final DateTime? at;
  final bool endOfTrack;
}
