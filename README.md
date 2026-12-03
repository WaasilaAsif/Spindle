# Spindle

Ad-free, open-source music player for the audio files already on your phone.

## Why
- **No Ads:** Enjoy your music without any interruptions.
- **Privacy:** No tracking, no internet permission, keeping your data safe.
- **Open Source:** Contribute to the development and customize your experience.

## Features

Early development (phase 1: Android). Working today:

- [x] Library: songs, albums, artists, folders, genres; exclude folders and short clips
- [x] Add music folders Android's media index misses (e.g. folders with `.nomedia`)
- [x] Background playback with notification, lock-screen and headphone controls
- [x] Queue, shuffle/repeat, gapless playback, resume where you left off (paused)
- [x] Playlists, with M3U8 import and export
- [x] Favourites, Recently added, Most played
- [x] Search
- [x] Sleep timer
- [x] Edit song info and covers inside Spindle (album covers kept separate)
- [x] Rewind: your listening stats, stored only on the phone
- [x] Themes: Minimal Light, Ink & Rose, Ink & Sky and Night Stream

Coming next:

- [x] Redesigned look: cover-coloured player, motion, custom greetings
- [x] Sound: equalizer, 3D / 4D sound, optional crossfade (off = gapless)
- [ ] Extract audio from local videos without re-encoding

Testing status of recent features: [docs/TESTING.md](docs/TESTING.md).

## Build from source
1. Install Flutter stable 3.50+ and Android Studio (Android SDK 36).
2. ```bash
   git clone https://github.com/WaasilaAsif/Spindle.git
   cd Spindle
   ```
3. ```bash
   flutter pub get
   ```
4. ```bash
   dart run build_runner build -d
   ```
5. With a phone connected over USB (USB debugging enabled):
   ```bash
   flutter run
   ```
6. ```bash
   flutter build apk --release
   ```

Minimum Android 8.0 (API 26).

## Project layout
- `lib/domain`: pure logic
- `lib/data`: database and indexer
- `lib/ui`: screens
- `lib/theme`: design tokens
- `lib/player`: playback engine
- `android/`: Kotlin media scanner, added-folder reader, file picker
- `pigeons/`: platform channel definitions

## Contributing
We welcome contributions! Please follow conventional commits and run `flutter analyze` and `flutter test` before submitting a pull request.

## License
This project is licensed under the [GPL-3.0-or-later](LICENSE) license.
