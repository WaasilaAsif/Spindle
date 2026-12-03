<div align="center">

<img src="docs/icon.svg" width="112" alt="Spindle icon: a disc on a spindle" />

# Spindle

**An ad-free, open-source music player for the songs already on your phone.**

No ads · No tracking · No internet permission · No account

![Platform](https://img.shields.io/badge/platform-Android%208%2B-FF6B8B?style=flat-square)
![Flutter](https://img.shields.io/badge/built%20with-Flutter-5AB0FF?style=flat-square)
![License](https://img.shields.io/badge/license-GPL--3.0--or--later-50C878?style=flat-square)
![Status](https://img.shields.io/badge/status-early%20development-D9481C?style=flat-square)

[Features](#features) · [Screens](#screens) · [Themes](#themes) · [Build](#build-from-source) · [Contributing](#contributing)

</div>

---

## Why Spindle?

| | |
|---|---|
| **Just your music** | Plays the audio files on your phone, in place. Nothing is copied or uploaded. |
| **Private by design** | The app has no internet permission, so it can't send data anywhere. Listening stats stay on the phone. |
| **No ads, ever** | Free and GPL-licensed. Nothing to unlock and nothing to subscribe to. |
| **Made to be yours** | Four themes, cover-coloured player, custom greetings, equalizer and 3D sound. |

## Features

<details open>
<summary><b>Library</b></summary>

- Songs, albums, artists, folders and genres
- Hide folders you don't want, and short clips (voice notes, ringtones)
- Add folders that Android's media index misses (for example ones with `.nomedia`)
- Edit song info and covers inside Spindle
- Fast search across everything

</details>

<details open>
<summary><b>Playback</b></summary>

- Background playback with notification, lock-screen and headphone controls
- Queue, shuffle and repeat, with true gapless playback
- Resumes where you left off, paused, so it never blasts music on launch
- Sleep timer: after a set time or at the end of a song
- Swipe the mini player away to stop

</details>

<details open>
<summary><b>Sound</b></summary>

- Equalizer with presets (Bass boost, Vocal, Loudness, Warm…) and per-band sliders
- 3D surround and "4D" room ambience (surround plus a hall or room around you)
- Optional crossfade of 1–12 seconds; off means gapless

</details>

<details open>
<summary><b>Organise</b></summary>

- Playlists, with M3U8 import and export
- Automatic Favourites, Recently added and Most played
- **Rewind**: your listening stats, kept only on your phone

</details>

<details>
<summary><b>Roadmap</b></summary>

- [x] Library, scanner, album art
- [x] Playback core: queue, gapless, notification, resume
- [x] Redesigned look: cover-coloured player, motion, themes
- [x] Organise: playlists, favourites, stats, search, sleep timer
- [x] Sound: equalizer, 3D / 4D, crossfade
- [x] Extract audio from local videos without re-encoding
- [ ] Performance tuning and first release
- [ ] Later: desktop, lyrics, theme editor, iPod click-wheel mode

Testing status of recent features: [docs/TESTING.md](docs/TESTING.md).

</details>

## Screens

<!-- To add a screenshot: save it as docs/screenshots/<name>.png and change
     the matching .svg below to .png. Portrait phone shots work best. -->

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/home.svg" width="200" alt="Home" /><br /><sub><b>Home</b><br />Greeting, now playing, quick picks</sub></td>
    <td align="center"><img src="docs/screenshots/library.svg" width="200" alt="Library" /><br /><sub><b>Library</b><br />Songs, albums, artists, genres</sub></td>
    <td align="center"><img src="docs/screenshots/album.svg" width="200" alt="Album" /><br /><sub><b>Album</b><br />Cover, tracks, play all</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/now-playing.svg" width="200" alt="Now Playing" /><br /><sub><b>Now Playing</b><br />Colours follow the cover</sub></td>
    <td align="center"><img src="docs/screenshots/night-stream.svg" width="200" alt="Night Stream player" /><br /><sub><b>Night Stream</b><br />Full-bleed cover player</sub></td>
    <td align="center"><img src="docs/screenshots/queue.svg" width="200" alt="Queue" /><br /><sub><b>Queue</b><br />Reorder and remove</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/search.svg" width="200" alt="Search" /><br /><sub><b>Search</b><br />Songs, albums, artists</sub></td>
    <td align="center"><img src="docs/screenshots/playlists.svg" width="200" alt="Playlists" /><br /><sub><b>Playlists</b><br />M3U8 import and export</sub></td>
    <td align="center"><img src="docs/screenshots/rewind.svg" width="200" alt="Rewind" /><br /><sub><b>Rewind</b><br />Your stats, on device</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/sound.svg" width="200" alt="Sound" /><br /><sub><b>Sound</b><br />EQ, 3D / 4D, crossfade</sub></td>
    <td align="center"><img src="docs/screenshots/edit-info.svg" width="200" alt="Edit info" /><br /><sub><b>Edit info</b><br />Tags and covers</sub></td>
    <td align="center"><img src="docs/screenshots/themes.svg" width="200" alt="Themes" /><br /><sub><b>Settings</b><br />Themes and greetings</sub></td>
  </tr>
</table>

## Themes

Pick one in **Settings → Theme**. The player also picks up colours from the album cover.

<p align="center"><img src="docs/themes.svg" width="100%" alt="The four themes: Minimal Light, Ink & Rose, Ink & Sky and Night Stream" /></p>

| Theme | Feel | Accent |
|---|---|---|
| **Minimal Light** | Warm paper, quiet and readable | ![#D9481C](https://img.shields.io/badge/-D9481C-D9481C?style=flat-square) |
| **Ink & Rose** | Deep ink with a soft rose glow (default dark) | ![#FF6B8B](https://img.shields.io/badge/-FF6B8B-FF6B8B?style=flat-square) |
| **Ink & Sky** | Cool night blue | ![#5AB0FF](https://img.shields.io/badge/-5AB0FF-5AB0FF?style=flat-square) |
| **Night Stream** | Near-black, full-bleed covers | ![#50C878](https://img.shields.io/badge/-50C878-50C878?style=flat-square) |

All text uses the bundled [Outfit](https://github.com/Outfitio/Outfit-Fonts) font (SIL Open Font License); nothing is downloaded at runtime.

## Privacy

<details>
<summary>What Spindle can and can't do</summary>

| Permission | Why |
|---|---|
| Read audio files | To list and play your music |
| Foreground service (media playback) | Keeps playing, with notification controls, when the screen is off |
| Wake lock | Stops the phone sleeping mid-song |
| ~~Internet~~ | **Not requested.** Spindle can't go online. |

Listening history, favourites and stats live in a local database on your phone. Full policy: [docs/PRIVACY.md](docs/PRIVACY.md).

</details>

## Build from source

<details open>
<summary>Steps</summary>

1. Install Flutter stable 3.50+ and Android Studio (Android SDK 36).
2. Clone and fetch packages:
   ```bash
   git clone https://github.com/WaasilaAsif/Spindle.git
   cd Spindle
   flutter pub get
   ```
3. Generate the database code:
   ```bash
   dart run build_runner build -d
   ```
4. With a phone connected over USB (USB debugging on):
   ```bash
   flutter run
   ```
5. Build a release APK:
   ```bash
   flutter build apk --release
   ```

Minimum Android 8.0 (API 26).

</details>

<details>
<summary>Project layout</summary>

| Folder | What's inside |
|---|---|
| `lib/domain` | Pure Dart logic (queue, equalizer curves, crossfade maths), unit-tested |
| `lib/data` | Database (drift) and the library indexer |
| `lib/player` | Playback engine on just_audio + audio_service |
| `lib/ui` | Screens and widgets |
| `lib/theme` | Design tokens and theme presets |
| `android/` | Kotlin media scanner, folder reader, sound effects |
| `pigeons/` | Typed channel definitions between Dart and Kotlin |

</details>

## Contributing

Contributions are welcome. Please use [conventional commits](https://www.conventionalcommits.org/) and run `flutter analyze` and `flutter test` before opening a pull request. New dependencies must be GPL-compatible (MIT, BSD, Apache-2.0 or LGPL are fine).

## License

[GPL-3.0-or-later](LICENSE). Free to use, study, share and change.
