# Spindle

Ad-free, open-source music player for the audio files already on your phone.

## Why
- **No Ads:** Enjoy your music without any interruptions.
- **Privacy:** No tracking, no internet permission, keeping your data safe.
- **Open Source:** Contribute to the development and customize your experience.

## Features

Early development: the library works; playback is the next milestone.

- [x] Library: songs, albums, artists, folders
- [ ] Background playback with lock-screen and headphone controls
- [ ] Queue
- [ ] Shuffle/repeat
- [ ] Gapless playback
- [ ] Optional crossfade
- [ ] Equalizer
- [ ] Sleep timer
- [ ] Playlists (M3U8)
- [ ] Search
- [ ] Extract audio from local videos without re-encoding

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
- `android/`: Kotlin scanner
- `pigeons/`: platform channel definitions

## Contributing
We welcome contributions! Please follow conventional commits and run `flutter analyze` and `flutter test` before submitting a pull request.

## License
This project is licensed under the [GPL-3.0-or-later](LICENSE) license.
