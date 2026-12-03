# Releasing Spindle

## 1. Create the upload key (once)

Play signs the app it ships with its own key (Play App Signing). You sign
uploads with an **upload key** that only you hold. Keep it outside the repo
and back it up (a password manager plus an offline copy). If it's lost, Play
can reset it, but that takes days.

```powershell
New-Item -ItemType Directory -Force D:\dev\keys
& "$env:ProgramFiles\Android\Android Studio\jbr\bin\keytool.exe" -genkeypair -v -keystore D:\dev\keys\spindle-upload.jks -keyalg RSA -keysize 4096 -validity 10000 -alias upload
```

keytool asks for the passwords and your name; type them yourself.

Then create `android/key.properties` (git-ignored, never commit it):

```properties
storeFile=D:/dev/keys/spindle-upload.jks
storePassword=<the store password>
keyAlias=upload
keyPassword=<the key password>
```

Without this file, release builds are signed with the debug key, which is
fine for testing but can't be uploaded to Play.

## 2. Measure before each release

```powershell
D:\dev\flutter\bin\flutter.bat run --profile
```

In a second terminal, with the app installed:

```powershell
.\tool\measure_startup.ps1 -Runs 5
```

Record the results in the table below. Also tap a song and read
`[perf] time-to-first-audio` from the `flutter run` output, and scroll the
Songs list with the performance overlay (press `P` in `flutter run`) to
check for red (slow) frames.

| Date | Build | Cold start (median) | First frame | Library scan | Time to first audio | Jank while scrolling |
|---|---|---|---|---|---|---|
| | | | | | | |

Targets: cold start under 1 s, time to first audio under 300 ms, no red
frames while scrolling Songs.

## 3. Build

```powershell
D:\dev\flutter\bin\flutter.bat build appbundle --release
```

The bundle is at `build/app/outputs/bundle/release/app-release.aab`. R8
shrinking is on for release builds (`android/app/build.gradle.kts`).

For a test APK to install directly:

```powershell
D:\dev\flutter\bin\flutter.bat build apk --release
```

## 4. Before uploading

- Bump `version:` in `pubspec.yaml` (`1.0.0+1` → `1.0.1+2`; the number after
  `+` must always go up).
- Install the release APK and run through `docs/TESTING.md` quickly:
  library, playback, notification, extraction, equalizer.
- Privacy policy URL for the Play listing:
  `https://github.com/WaasilaAsif/Spindle/blob/main/docs/PRIVACY.md`
- Data safety form: "No data collected", "No data shared".
- Tag the release: `git tag v1.0.0` and push with `git push --follow-tags`.
