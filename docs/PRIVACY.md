# Spindle privacy policy

_Last updated: 4 December 2026_

Spindle is a music player for audio files stored on your device. It is
free, open source (GPL-3.0-or-later) and has no ads.

## The short version

Spindle does not collect, send or share any data. It has no internet
permission, so it cannot connect to the internet at all.

## What Spindle reads on your device

| What | Why | Where it stays |
|---|---|---|
| Your audio files and their tags (title, artist, album, cover art) | To show your library and play your music | On your device. Files are read where they are; nothing is copied elsewhere. |
| Folders you add yourself | To include music Android's media index misses | On your device. You can remove them in Settings. |
| A video you pick to extract audio from | To copy its audio into Music/Spindle | Spindle only sees the video you pick, and never changes it. |

## What Spindle stores on your device

- Your library index, playlists, favourites and settings.
- Listening history used for **Rewind** stats and Most played.
- Edits you make to song info and covers.
- Audio you extract from videos, saved to `Music/Spindle`.

This data is stored only in Spindle's private storage on your device (and
extracted audio in your Music folder). It is deleted when you uninstall
Spindle or clear its data, except extracted audio, which stays in your
Music folder like any other song.

## What Spindle does not do

- No account or sign-in.
- No analytics, crash reporting, tracking or advertising IDs.
- No third-party services or SDKs that send data.
- No internet access (the `INTERNET` permission is not requested).

## Permissions

| Permission | Used for |
|---|---|
| Read audio (`READ_MEDIA_AUDIO`, or `READ_EXTERNAL_STORAGE` on Android 12 and older) | Listing and playing your music |
| Write storage (`WRITE_EXTERNAL_STORAGE`, Android 9 and older only) | Saving extracted audio to Music/Spindle |
| Foreground service, media playback | Playing in the background with notification controls |
| Wake lock | Keeping playback going while the screen is off |

## Children

Spindle doesn't collect personal information from anyone, including
children.

## Changes

If this policy changes, the new version will be published here with a new
date. Because Spindle has no internet access, it cannot notify you itself.

## Contact

Questions: open an issue at
<https://github.com/WaasilaAsif/Spindle/issues>.
