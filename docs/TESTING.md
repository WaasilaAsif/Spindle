# Phone test to-dos

Features that are built but not yet tried on the phone. Tick a box when it
works; if something fails, note what you saw under the item.

Run the app: `cd D:\notify; D:\dev\flutter\bin\flutter.bat run`

## 1. Add a music folder (SAF) — commit 8d13172

Setup: make a folder, e.g. `Music/Hidden`, put one or two MP3s in it, and add
an empty file named `.nomedia` there (Android's media index then ignores it).

- [ ] Before adding: the songs in `Music/Hidden` do **not** appear in Songs.
- [ ] Settings → Library → **Add a music folder** opens the system folder picker.
- [ ] Pick `Music/Hidden` → **Use this folder** → **Allow**. The folder shows in the list.
- [ ] Its songs now appear in Songs, with title/artist/album from their tags.
- [ ] They also appear under Albums, Artists and Folders; embedded cover art shows.
- [ ] They play, and seek works.
- [ ] Close the app fully and reopen: the folder and its songs are still there.
- [ ] Add a folder that is **already** indexed normally (e.g. `Music`): no song appears twice.
- [ ] Tap **Remove** on the folder: its songs leave the library; the files are untouched.
- [ ] Cancel the picker without choosing: nothing happens, no error.

## 2. M3U8 playlist import / export — commit 6a4be79

- [ ] Open a playlist with a few songs → ⋮ → **Export as .m3u8** → save to Downloads.
- [ ] Open the saved file in a text editor/file viewer: starts with `#EXTM3U`,
      one `#EXTINF` line + a `/storage/emulated/0/...` path per song.
- [ ] Playlists → **Import playlist file** → pick that file. The name field is prefilled.
- [ ] Toast says "Imported N of N songs" and the new playlist opens in the same order.
- [ ] Import a playlist made elsewhere (PC player, other app, or edit the paths
      to e.g. `D:\Music\...`): songs still match by file name / artist - title.
- [ ] A file whose songs aren't on the phone: toast reports how many were missing, no crash.
- [ ] An empty playlist: ⋮ → Export is greyed out.

## 3. Album covers separate from song covers — commit 07600a0

- [ ] Open an album → edit (pencil) → **Change album cover** → pick an image → Save.
- [ ] The album's header and its tile in Albums show the new cover.
- [ ] The songs inside still show their **own** covers (in the list, mini player, notification).
- [ ] Edit one song → **Change cover**: only that song changes.
- [ ] Album edit → **Remove custom cover**: album goes back to its original art.
- [ ] Edit album name/artist and change the cover in the same save: the cover follows the renamed album.

## 4. Ink & Rose / Ink & Sky themes

- [ ] Settings → Theme → **Ink & Rose**: blue-black background, pink buttons and chips.
- [ ] Settings → Theme → **Ink & Sky**: blue-grey background, sky-blue accent.
- [ ] **Match system** with the phone in dark mode shows Ink & Rose.
- [ ] Text is easy to read on both (lists, mini player, dialogs).

## 5. Outfit font

- [ ] All text (titles, lists, buttons, dialogs) is in Outfit: rounded letters, a single-storey "a".
- [ ] With your large system font, nothing new overflows (Home cards, album grid, Now Playing).
- [ ] Settings → About → **Open-source licences** lists "Outfit font" with its OFL licence.

## 6. Richer Home and player (M3)

- [ ] **Now Playing**: the background fades from a colour taken from the cover; the play
      button, seek bar, shuffle and repeat use that colour too. Try 3 albums with
      different covers: each looks different, and the colour blends when the song changes.
- [ ] A song with no cover falls back to the theme accent (no crash, no grey blob).
- [ ] The cover has rounded corners and a soft shadow; the album name shows at the top.
- [ ] **Mini player** is a rounded card above the tab bar, lightly tinted by the cover,
      with a thin progress line along its bottom.
- [ ] Opening/closing Now Playing still animates the cover smoothly.
- [ ] **Home**: greeting in bold; "Now playing" / "Continue listening" label; quick
      tiles have round tinted icons; Rewind card is a matte rose tint (not glossy), a bit shorter, with light text.
- [ ] Check all of this in Minimal · Light too (text readable, nothing washed out).
- [ ] Large system font: nothing overflows on Home, mini player or Now Playing.

## 7. Motion polish (M3)

- [ ] Tapping the mini player slides Now Playing **up from the bottom**; closing slides it down.
- [ ] On Now Playing, a quick **downward swipe** closes it (the seek bar still drags normally).
- [ ] Play/pause icon pops between states (mini player and Now Playing).
- [ ] The big play button shrinks slightly while your finger is on it.
- [ ] Skipping to the next song: cover and title cross-fade with a small upward slide,
      in both the mini player and Now Playing. No jumping layout.
- [ ] Phone Settings → Accessibility → **Remove animations** on: Spindle's own animations
      stop (instant changes), and nothing breaks. Turn it back off afterwards.

## 8. Night Stream player (M3)

Settings → Theme → **Night Stream**, then open Now Playing.

- [ ] The cover fills the whole width at the top, running up under the status bar,
      and its bottom melts into the background colour.
- [ ] Close, album name, timer and queue icons at the top stay readable even on a white cover.
- [ ] Big bold title with the heart (favourite) next to it; tapping it works.
- [ ] The background is tinted by the cover; play button and seek bar take the cover colour.
- [ ] Opening from the mini player: the small cover grows into the big one smoothly.
- [ ] Large system font and a short phone screen: the cover shrinks, nothing overflows.
- [ ] Switching back to Ink & Rose shows the normal (centred cover) player.

## 9. Bottom bars, swipe to stop, greetings

- [ ] The gap above the tab bar icons is smaller (some space remains).
- [ ] The mini player spans the full width, sits on the tab bar; no black band around it.
- [ ] Swipe the mini player left or right: music stops, the notification goes away,
      the mini player disappears. Reopening the app does **not** bring that queue back.
- [ ] Playing any song afterwards brings the mini player back.
- [ ] Settings → Look → **Home greetings**: set your own text for one part of the day,
      Save → Home shows it at that time. Blank fields keep the default.
- [ ] Long-press the greeting on Home opens the same editor. **Reset all** restores defaults.

## 10. Tab switching

- [ ] Tapping Home / Library / Search / Playlists: the new tab fades in with a slight
      zoom instead of snapping. Each tab still keeps its scroll position.

## 11. Equalizer (M5) — passed on phone 2026-12-04

Open it from Settings → Playback → **Equalizer**, or the wave icon on Now Playing.

- [ ] Before any song has played since launch: "Play a song to adjust the bands".
- [ ] With a song loaded: one slider per band (usually 5, from ~60 Hz to ~14 kHz).
- [ ] **Use equalizer** on → pick **Bass boost**: you clearly hear more bass. **Flat** sounds normal.
- [ ] Try Treble boost, Vocal, Loudness, Warm: each sounds different.
- [ ] Move a slider: the preset switches to **Custom**, and the change is audible.
- [ ] **Use equalizer** off: sound returns to normal; sliders are greyed out.
- [ ] Close and reopen the app, play a song: your equalizer setting is still applied.
- [ ] Works with Bluetooth headphones as well as the speaker.

## 12. 3D / 4D sound (M5) — passed on phone 2026-12-04

Sound screen (Settings → Playback → **Sound**, or the wave icon on Now Playing). Use headphones.

- [ ] **3D**: the music sounds wider, more "around" your head. **Off** sounds normal again.
- [ ] **4D**: wide plus a hall/room echo around you. Try the room chips (Small room … Plate).
- [ ] Surround strength slider changes how wide it sounds.
- [ ] If the phone can't do an effect, a grey note says so (instead of silently doing nothing).
- [ ] Setting is kept after closing and reopening the app.

## 13. Crossfade (M5) — passed on phone 2026-12-04

- [ ] **Crossfade** off (default): songs follow each other with no gap, like before.
- [ ] On, 6 s: near the end of a song, the next one fades in while this one fades out.
      No volume dip in the middle, no jump or stutter.
- [ ] The notification / mini player switch to the next song when the fade starts.
- [ ] Pause during a fade: both stop; Play continues the new song at full volume.
- [ ] Skip or seek during a fade: the old tail stops at once, no leftover sound.
- [ ] Repeat one: no crossfade (the song simply restarts).
- [ ] With the equalizer / 3D on, the fading-out song sounds the same as before the fade.
- [ ] Try 1 s and 12 s; try with the screen off (background) too.

## 14. Extract audio from a video (M6) — basic flow passed on phone 2026-12-04
Home → **Extract audio** (or Settings → Playback → Extract audio from a video).
- [ ] Pick a phone-camera video (usually AAC audio): the result says "Copied the original AAC audio", and a `.m4a` appears in `Music/Spindle/` (check in the Files app).
- [ ] The progress bar moves; **Cancel** mid-way leaves no half-written file behind.
- [ ] **Play now** plays the new song (if it says "still adding", wait a few seconds and tap again).
- [ ] The original video is still in the gallery, unchanged.
- [ ] Extract the same video twice: the second file is named "… (1).m4a", nothing is overwritten.
- [ ] A downloaded `.webm` / `.mkv` video (Opus or other audio): either copied (`.ogg`) or "Converted … to AAC 256 kbps"; it plays and sounds right.
- [ ] A screen recording with no sound: a clear "This video has no audio track." message.
- [ ] Leave the screen during a long extraction and come back: it's still running or done.
