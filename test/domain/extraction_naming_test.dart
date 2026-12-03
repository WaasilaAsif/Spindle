import 'package:flutter_test/flutter_test.dart';
import 'package:spindle/domain/extraction/naming.dart';

void main() {
  test('drops the video extension', () {
    expect(audioBaseName('Concert clip.mp4'), 'Concert clip');
    expect(audioBaseName('VID_2026.webm'), 'VID_2026');
  });

  test('keeps dots that are not an extension', () {
    expect(audioBaseName('Live v2.0 final'), 'Live v2.0 final');
  });

  test('replaces characters files cannot hold and tidies spaces', () {
    expect(audioBaseName('a/b:c*d?.mkv'), 'a_b_c_d_');
    expect(audioBaseName('  lots   of  space  .mp4'), 'lots of space');
  });

  test('falls back when nothing is left, and caps length', () {
    expect(audioBaseName('.mp4'), 'Extracted audio');
    expect(audioBaseName('...'), 'Extracted audio');
    expect(audioBaseName('${'x' * 300}.mp4').length, 120);
  });

  test('codec labels', () {
    expect(codecLabel('audio/mp4a-latm'), 'AAC');
    expect(codecLabel('audio/ac3'), 'Dolby Digital (AC-3)');
    expect(codecLabel('audio/amr-wb'), 'AMR-WB');
  });
}
