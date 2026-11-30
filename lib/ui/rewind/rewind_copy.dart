import 'dart:math';

/// Playful lines for Rewind. First draft by the owner's local Ollama model
/// (qwen2.5-coder), then edited: no period-specific words ("today"), no
/// gendered jokes, only placeholders we actually fill.
abstract final class RewindCopy {
  static const minutes = [
    'You gave your ears {minutes} minutes of attention. They say thanks.',
    '{hours} hours of music. That is a whole lot of good decisions.',
    'Time flies when you are listening: {minutes} minutes, gone.',
    '{hours} hours on the spindle. Somebody loves their library.',
  ];
  static const topSong = [
    '{title} — {plays} plays. Basically your anthem.',
    "Can't get enough of {title}? {plays} spins says no.",
    '{title} lived on repeat: {plays} plays and counting.',
    'Your go-to was {title}. {plays} times. That is dedication.',
  ];
  static const topArtist = [
    '{artist} was your MVP.',
    'Through and through, a {artist} fan.',
    '{artist} kept showing up. You kept letting them.',
    'If {artist} had a fan club, you would be running it.',
  ];
  static const topGenre = [
    'Mostly {genre}. A person of taste.',
    "You couldn't resist the {genre} vibes.",
    '{genre} is your home base.',
    'Your musical universe orbits {genre}.',
  ];
  static const nightOwl = [
    'Night owl. Your best listening happens after dark.',
    'Midnight magic: your library comes alive late.',
    'The night shift belongs to you and your headphones.',
  ];
  static const earlyBird = [
    'Early bird. Music before most people find their socks.',
    'Morning listener: you start the day on the right note.',
    'Sunrise soundtrack specialist.',
  ];
  static const daytime = [
    'Daytime listener: music and sunshine.',
    'You keep the day moving with a soundtrack.',
    'Nine to five? More like nine to five songs an hour.',
  ];
  static const streak = [
    '{days} days in a row. The streak is real.',
    'Day after day — {days} of them, back to back.',
    '{days}-day listening streak. Unstoppable.',
  ];
  static const variety = [
    '{songs} different songs. Certified explorer.',
    'You spun {songs} different tracks. Variety is your thing.',
    '{songs} songs in the mix. Nobody can call you predictable.',
  ];
  static const empty = [
    'Nothing to rewind yet. Press play and come back later.',
    'Your story starts with the next song you play.',
  ];

  /// Stable pick per day so lines don't change on every rebuild.
  static String pick(List<String> lines, Map<String, Object> values) {
    final today = DateTime.now();
    final seed = today.year * 400 + today.month * 32 + today.day + lines.length;
    var s = lines[Random(seed).nextInt(lines.length)];
    values.forEach((k, v) => s = s.replaceAll('{$k}', '$v'));
    return s;
  }
}
