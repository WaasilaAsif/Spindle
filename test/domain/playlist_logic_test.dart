import 'package:flutter_test/flutter_test.dart';
import 'package:spindle/domain/library/playlist_logic.dart';

void main() {
  test('moveItem', () {
    expect(moveItem([1, 2, 3, 4], 0, 2), [2, 3, 1, 4]);
    expect(moveItem([1, 2, 3, 4], 3, 0), [4, 1, 2, 3]);
    expect(moveItem([1, 2, 3], 1, 1), [1, 2, 3]);
    expect(moveItem([1, 2, 3], 5, 0), [1, 2, 3]);
  });

  test('countsAsPlay', () {
    const s = Duration(seconds: 1);
    expect(countsAsPlay(s * 29, s * 240), isFalse);
    expect(countsAsPlay(s * 30, s * 240), isTrue);
    expect(countsAsPlay(s * 10, s * 20), isTrue); // half of a short track
    expect(countsAsPlay(s * 9, s * 20), isFalse);
  });

  test('cleanPlaylistName', () {
    expect(cleanPlaylistName('  Road   trip ', []), 'Road trip');
    expect(cleanPlaylistName('', []), 'New playlist');
    expect(cleanPlaylistName('Chill', ['chill']), 'Chill 2');
    expect(cleanPlaylistName('Chill', ['Chill', 'Chill 2']), 'Chill 3');
  });
}
