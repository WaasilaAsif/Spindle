import 'package:flutter_test/flutter_test.dart';
import 'package:spindle/domain/library/m3u.dart';

MatchCandidate c(
  String id,
  String folder,
  String file, {
  String title = '',
  String artist = '',
}) => MatchCandidate(
  id: id,
  folder: folder,
  fileName: file,
  title: title,
  artist: artist,
);

void main() {
  test('build then parse round-trips', () {
    final text = buildM3u8([
      const M3uEntry(
        path: '/storage/emulated/0/Music/a.mp3',
        title: 'Faded',
        artist: 'Alan Walker',
        durationSec: 212,
      ),
      const M3uEntry(path: '/storage/emulated/0/Music/b.mp3', title: 'B'),
    ], name: 'Mix');
    expect(text, startsWith('#EXTM3U\n#PLAYLIST:Mix\n'));
    final back = parseM3u(text);
    expect(back, hasLength(2));
    expect(back[0].title, 'Faded');
    expect(back[0].artist, 'Alan Walker');
    expect(back[0].durationSec, 212);
    expect(back[1].title, 'B');
    expect(back[1].durationSec, isNull);
  });

  test('parse tolerates BOM, CRLF, plain lists, file URLs, Windows paths', () {
    final e = parseM3u(
      '\uFEFF#EXTM3U\r\n\r\nD:\\Music\\x.mp3\r\n'
      'file:///sdcard/My%20Music/y.flac\r\n#random\r\nz.mp3',
    );
    expect(e.map((x) => x.path), [
      'D:/Music/x.mp3',
      '/sdcard/My Music/y.flac',
      'z.mp3',
    ]);
  });

  test('matches by file name, then deeper folders, then EXTINF', () {
    final lib = [
      c('1', 'Music/A/', 'song.mp3', title: 'Song', artist: 'X'),
      c('2', 'Music/B/', 'song.mp3', title: 'Song', artist: 'Y'),
      c('3', 'Download/', 'unique.mp3', title: 'Unique'),
      c('4', 'Music/', 'other.mp3', title: 'Hello', artist: 'Z'),
    ];
    final ids = matchEntries([
      const M3uEntry(path: 'E:/Phone/Music/B/song.mp3'), // folder decides
      const M3uEntry(path: 'C:/Old/unique.MP3'), // file name, any case
      const M3uEntry(path: 'gone.mp3', title: 'Hello', artist: 'z'),
      const M3uEntry(path: 'song.mp3'), // ambiguous, no info
      const M3uEntry(path: 'missing.mp3', title: 'Nope'),
    ], lib);
    expect(ids, ['2', '3', '4', null, null]);
  });

  test('playlist file names are safe', () {
    expect(playlistFileName('Gym: 2025/26'), 'Gym  2025 26.m3u8');
    expect(playlistFileName('  '), 'Playlist.m3u8');
  });
}
