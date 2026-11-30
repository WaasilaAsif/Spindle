import 'package:flutter_test/flutter_test.dart';
import 'package:spindle/domain/player/queue_snapshot.dart';

void main() {
  const snap = QueueSnapshot(
    trackIds: ['a', 'b', 'c', 'd'],
    index: 2,
    positionMs: 61000,
    shuffle: true,
    repeat: RepeatMode.all,
  );

  test('json round-trip', () {
    final back = QueueSnapshot.fromJson(snap.toJson());
    expect(back.trackIds, snap.trackIds);
    expect(back.index, 2);
    expect(back.positionMs, 61000);
    expect(back.shuffle, isTrue);
    expect(back.repeat, RepeatMode.all);
  });

  test('malformed json yields empty, never throws', () {
    expect(QueueSnapshot.fromJson('{nope').isEmpty, isTrue);
    expect(QueueSnapshot.fromJson('{"ids": 3}').isEmpty, isTrue);
    expect(QueueSnapshot.fromJson(null).isEmpty, isTrue);
  });

  group('restrictTo', () {
    test('keeps current song and position when it survives', () {
      final r = snap.restrictTo({'a', 'c', 'd'});
      expect(r.trackIds, ['a', 'c', 'd']);
      expect(r.index, 1);
      expect(r.positionMs, 61000);
    });

    test('current song gone → next survivor, position reset', () {
      final r = snap.restrictTo({'a', 'd'});
      expect(r.trackIds, ['a', 'd']);
      expect(r.index, 1); // 'd'
      expect(r.positionMs, 0);
    });

    test('only earlier songs survive → start of queue', () {
      final r = snap.restrictTo({'a', 'b'});
      expect(r.index, 0);
      expect(r.positionMs, 0);
    });

    test('nothing survives → empty', () {
      expect(snap.restrictTo({}).isEmpty, isTrue);
    });

    test('keeps shuffle/repeat settings', () {
      final r = snap.restrictTo({'c'});
      expect(r.shuffle, isTrue);
      expect(r.repeat, RepeatMode.all);
    });
  });

  test('previous restarts after 3 s', () {
    expect(shouldRestartInsteadOfPrevious(const Duration(seconds: 2)), isFalse);
    expect(shouldRestartInsteadOfPrevious(const Duration(seconds: 4)), isTrue);
  });
}
