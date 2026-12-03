// Naming for audio pulled out of a video. Pure Dart, unit-tested.

/// File name (without extension) for audio extracted from [videoName]:
/// drops the video's extension and characters Android file names can't hold.
String audioBaseName(String videoName) {
  var s = videoName.trim();
  final dot = s.lastIndexOf('.');
  if (dot >= 0 && s.length - dot <= 6) s = s.substring(0, dot);
  s = s
      .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '_')
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'^[\s.]+|[\s.]+$'), '');
  if (s.length > 120) s = s.substring(0, 120).trimRight();
  return s.isEmpty ? 'Extracted audio' : s;
}

/// Friendly name for an audio MIME type from MediaExtractor.
String codecLabel(String mime) => switch (mime) {
  'audio/mp4a-latm' => 'AAC',
  'audio/mpeg' => 'MP3',
  'audio/opus' => 'Opus',
  'audio/vorbis' => 'Vorbis',
  'audio/ac3' => 'Dolby Digital (AC-3)',
  'audio/eac3' => 'Dolby Digital Plus',
  'audio/flac' => 'FLAC',
  'audio/raw' => 'PCM',
  _ => mime.startsWith('audio/') ? mime.substring(6).toUpperCase() : mime,
};
