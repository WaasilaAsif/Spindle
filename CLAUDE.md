# Spindle — project guide for Claude sessions

Open-source (GPL-3.0), ad-free music player for **local** audio files. Flutter/Dart.
Owner reviews every milestone; owner knows Android/Java well, is new to Dart —
briefly explain non-obvious Dart/Flutter in handover notes.

## Fixed decisions (do not change without asking the owner)
- App name **Spindle**, applicationId / package **`io.github.waasilaasif.spindle`** (permanent on Play).
- License **GPL-3.0-or-later**. Every new dependency must be GPL-compatible (MIT/BSD/Apache-2.0/LGPL ok).
- Phase 1 = Android only. minSdk 26, targetSdk = Play's current requirement (36 as of 2026-08-31).
- **No `INTERNET` permission** in phase 1. No `MANAGE_EXTERNAL_STORAGE`. No `READ_MEDIA_VIDEO`
  (Play photo/video policy) — videos for extraction come from the system picker.
  No `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` — use an in-app help card that deep-links to battery settings.
- Never use `ffmpeg_kit_flutter` (retired). Transcode fallback = Android MediaCodec → AAC 256 kbps.
- Extracted audio goes to public `Music/Spindle/` via MediaStore; original video is kept.
- Library: index all MediaStore audio, minus user-excluded folders and tracks shorter than a
  configurable minimum (default 30 s). Read files in place, never copy.
- Playlists: M3U8 import/export. Auto playlists: Favorites, Recently added, Most played. Stats local only.
- Resume on launch = restore queue + position, **paused**. No auto-play on headphone reconnect.
- Themes in phase 1: **Minimal** (light/dark/system) + **Dark streaming** style, with album-art accent
  colour on the player. iPod click-wheel mode and theme editor come later — the token system must
  already support them (PlayerLayout token).
- Fonts: bundled OFL fonts only, never fetched at runtime.
- No Spotify/Apple names, logos or trademarked designs anywhere.
- No lyrics in phase 1. No URL/YouTube downloading ever.

## Stack (verify on pub.dev before adding/upgrading anything — packages get abandoned)
- just_audio (engine), audio_service + audio_session (background/media session; ⚠️ audio_service last
  released 2025-04 — kept behind `PlayerEngine` interface; fallback = own Kotlin Media3 MediaSessionService)
- drift (+ drift_flutter) for SQLite, flutter_riverpod (no codegen) for DI/state, go_router,
  pigeon for type-safe platform channels, permission_handler.
- Own Kotlin MediaStore scanner + thumbnailer (no on_audio_query).

## Architecture
Dependencies point one way: `ui → features/providers → domain ← data/platform`.
```
lib/app/        bootstrap, router, providers wiring
lib/core/       small utils, perf markers, logging
lib/domain/     pure Dart models + logic (no Flutter imports) — unit-tested
lib/data/db/    drift schema, DAOs
lib/data/library/ indexer (diff + apply), MediaStore source, art cache
lib/platform/   pigeon-generated Dart bindings (do not edit *.g.dart)
lib/player/     PlayerEngine impl (M2)
lib/extraction/ extractor client (M6)
lib/theme/      design tokens (SpindleTokens ThemeExtension) + presets
lib/ui/         screens & widgets; read state only through providers
pigeons/        pigeon API definitions (source of truth for channels)
android/app/src/main/kotlin/io/github/waasilaasif/spindle/  native code
```
- Primary keys are app-generated UUID strings + `updatedAt` columns (phase-2 sync friendly).
- Track identity survives file moves: unmatched new rows are linked to vanished rows by a
  metadata fingerprint (title|artist|album|duration|size).
- Cold start shows the DB immediately; MediaStore diff runs after first frame and on
  ContentObserver/app-resume events. Heavy work never on the UI isolate/main thread
  (pigeon TaskQueue background thread on Kotlin side, drift background isolate on Dart side).

## Conventions
- Conventional commits (`feat:`, `fix:`, `chore:` …). Small commits; tag each milestone `m0`, `m1`, …
- `dart format` + `flutter analyze` clean before committing. Generated files are committed.
- Regenerate code: `dart run build_runner build -d` (drift) and
  `dart run pigeon --input pigeons/library_api.dart` (channels).
- Tests: `flutter test`. Core logic (queue, indexing diff, DB) must have tests.
- After each milestone: stop and report what changed, how to test on the phone, what to review.

## Toolchain (owner's machine)
- Gradle can't run from Claude's sandboxed shell here (loopback socket / profile access). Owner runs
  `flutter build`/`flutter run` in their terminal; Claude can use adb (platform-tools) and Dart tools.
- Username contains a space: PUB_CACHE=D:\dev\pub-cache. compileSdk 37 (permission_handler).
- Flutter 3.50 deprecates `package:flutter/material.dart` → import `package:material_ui/material_ui.dart`.
- Low-stakes text drafting (docs, store copy) goes to the owner's local Ollama via tool/ollama_draft.ps1.
- Flutter SDK at `D:\dev\flutter` (stable channel). Android SDK at `%LOCALAPPDATA%\Android\Sdk`.
- Test device: Samsung Galaxy A17 (latest Android) over USB.

## Roadmap
- [x] M0 setup & skeleton
- [x] M1 library: scanner, DB, indexer, songs/albums/artists/folders views, art thumbnails, exclusions
- [x] M2 playback core: queue, shuffle/repeat, gapless, media notification, focus, noisy, resume, battery help
- [x] M3 look: player screen, Minimal + Dark streaming presets, album-art accent, motion
  - Owner feedback: UI "too plain". Minimal·Dark is now Ink & Rose (owner pick, 2026-12-03); Ink & Sky kept as an extra preset;
    other presets liked. Navigation should be easier (consider bottom nav).
- [x] M4 organise (+ tag/cover edits inside Spindle, genres as tags, Rewind stats): playlists, M3U8, favourites/recent/most played, FTS search, sleep timer,
  SAF "add folder" for folders MediaStore misses (moved from M1)
- [x] M5 sound: equalizer, crossfade toggle (two-player mode; off = true gapless), 3D / 4D (Virtualizer + EnvironmentalReverb)
- [x] M6 extraction: video picker, MediaExtractor+MediaMuxer remux, MediaCodec fallback, progress
- [ ] M7 perf + release prep: measured startup/TTFA/frame times, R8, signing, privacy policy
- Phase 2 (plan only): Windows/Linux (needs non-audio_service media controls), web (client for
  self-hosted server; browsers can't index local folders in place), sync, lyrics, theme editor,
  shareable themes, tag/art editor, Play Store release.
