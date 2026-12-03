import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers.dart';
import '../data/db/collections.dart';
import '../data/db/database.dart';
import '../domain/player/queue_snapshot.dart';
import '../domain/player/equalizer.dart';
import '../domain/player/sound.dart';
import 'spindle_audio_handler.dart';

const _snapshotKey = 'player.snapshot';

/// Starts the audio service once, lazily — first touched *after* the first
/// frame so it never delays cold start.
final audioHandlerProvider = FutureProvider<SpindleAudioHandler>((ref) async {
  final db = ref.read(databaseProvider);
  return AudioService.init(
    builder: () => SpindleAudioHandler(
      artwork: ref.read(artworkApiProvider),
      onSnapshot: (s) => db.setValue(_snapshotKey, s.toJson()),
      onPlayed: db.recordPlay,
      onListened: db.recordListen,
    ),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'io.github.waasilaasif.spindle.playback',
      androidNotificationChannelName: 'Playback',
      androidNotificationChannelDescription:
          'Controls for the song that is playing',
      // Stay a foreground service while paused: resuming later can't be
      // blocked by Android 12+ background-start rules, and Samsung is less
      // likely to kill us. The notification's ✕ (stop) dismisses it.
      androidStopForegroundOnPause: false,
      androidNotificationOngoing: false,
    ),
  );
});

MediaItem trackToMediaItem(Track t) => MediaItem(
  id: t.id,
  title: t.title,
  artist: t.artist.isEmpty ? null : t.artist,
  album: t.album.isEmpty ? null : t.album,
  duration: Duration(milliseconds: t.durationMs),
  extras: {
    'uri': t.uri,
    'albumSourceId': t.albumSourceId,
    'art': ?t.artOverride, // custom cover, if any
  },
);

class PlayerController {
  PlayerController(this._ref);
  final Ref _ref;

  Future<SpindleAudioHandler> get _handler =>
      _ref.read(audioHandlerProvider.future);

  Future<void> playTracks(List<Track> tracks, int index) async =>
      (await _handler).playItems([
        for (final t in tracks) trackToMediaItem(t),
      ], index);

  Future<void> playNext(Track t) async =>
      (await _handler).playNext(trackToMediaItem(t));

  Future<void> addToQueue(Track t) async =>
      (await _handler).addQueueItem(trackToMediaItem(t));

  /// Restore last queue + position, paused. Tracks deleted or hidden since
  /// then are dropped (see QueueSnapshot.restrictTo).
  Future<void> restoreLastSession() async {
    final db = _ref.read(databaseProvider);
    final snap = QueueSnapshot.fromJson(await db.getValue(_snapshotKey));
    final handler = await _handler;
    if (snap.isEmpty || handler.queue.value.isNotEmpty) return;
    final found = {
      for (final t in await db.tracksByIds(snap.trackIds)) t.id: t,
    };
    final usable = snap.restrictTo(found.keys.toSet());
    if (usable.isEmpty) return;
    await handler.restore([
      for (final id in usable.trackIds) trackToMediaItem(found[id]!),
    ], usable);
  }
}

final playerControllerProvider = Provider((ref) => PlayerController(ref));

// Streams the UI listens to. They stay empty until the service is up.
final mediaItemProvider = StreamProvider<MediaItem?>((ref) async* {
  yield* (await ref.watch(audioHandlerProvider.future)).mediaItem;
});
final playbackStateProvider = StreamProvider<PlaybackState>((ref) async* {
  yield* (await ref.watch(audioHandlerProvider.future)).playbackState;
});
final queueProvider = StreamProvider<List<MediaItem>>((ref) async* {
  yield* (await ref.watch(audioHandlerProvider.future)).queue;
});

const _eqKey = 'player.equalizer';

/// Equalizer setting: loaded from the DB, saved and applied on every change.
class EqController extends AsyncNotifier<EqState> {
  @override
  Future<EqState> build() async {
    final s = EqState.fromJson(
      await ref.read(databaseProvider).getValue(_eqKey),
    );
    final handler = await ref.read(audioHandlerProvider.future);
    unawaited(handler.applyEq(s)); // waits for the first song if needed
    return s;
  }

  Future<void> set(EqState s) async {
    state = AsyncData(s);
    await ref.read(databaseProvider).setValue(_eqKey, s.toJson());
    final handler = await ref.read(audioHandlerProvider.future);
    await handler.applyEq(s);
  }
}

final eqProvider = AsyncNotifierProvider<EqController, EqState>(
  EqController.new,
);

const _soundKey = 'player.sound';

/// Crossfade + 3D / 4D: loaded from the DB, saved and applied on change.
class SoundController extends AsyncNotifier<SoundState> {
  @override
  Future<SoundState> build() async {
    final s = SoundState.fromJson(
      await ref.read(databaseProvider).getValue(_soundKey),
    );
    final handler = await ref.read(audioHandlerProvider.future);
    await handler.applySound(s);
    return s;
  }

  Future<void> set(SoundState s) async {
    state = AsyncData(s);
    await ref.read(databaseProvider).setValue(_soundKey, s.toJson());
    final handler = await ref.read(audioHandlerProvider.future);
    await handler.applySound(s);
  }
}

final soundProvider = AsyncNotifierProvider<SoundController, SoundState>(
  SoundController.new,
);
