// Pigeon definition for the Android library scanner.
// Regenerate with:  dart run pigeon --input pigeons/library_api.dart
import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/platform/library_api.g.dart',
    dartPackageName: 'spindle',
    kotlinOut: 'android/app/src/main/kotlin/io/github/waasilaasif/spindle/LibraryApi.g.kt',
    kotlinOptions: KotlinOptions(package: 'io.github.waasilaasif.spindle'),
  ),
)
class StampMsg {
  StampMsg(this.sourceId, this.dateModifiedMs, this.sizeBytes);
  String sourceId;
  int dateModifiedMs;
  int sizeBytes;
}

class TrackMsg {
  TrackMsg({
    required this.sourceId,
    required this.uri,
    required this.folder,
    required this.fileName,
    required this.title,
    required this.artist,
    required this.album,
    required this.albumArtist,
    required this.albumSourceId,
    required this.durationMs,
    required this.sizeBytes,
    required this.mimeType,
    required this.dateAddedMs,
    required this.dateModifiedMs,
    this.trackNumber,
    this.discNumber,
    this.year,
    required this.genre,
  });
  String sourceId;
  String uri;
  String folder;
  String fileName;
  String title;
  String artist;
  String album;
  String albumArtist;
  String albumSourceId;
  int durationMs;
  int sizeBytes;
  String mimeType;
  int dateAddedMs;
  int dateModifiedMs;
  int? trackNumber;
  int? discNumber;
  int? year;
  String genre;
}

/// Implemented in Kotlin. All methods run on a background thread.
@HostApi()
abstract class LibraryHostApi {
  /// Build.VERSION.SDK_INT — decides which storage permission to request.
  int sdkInt();

  /// Cheap pass: id + modified time + size for every audio row.
  @TaskQueue(type: TaskQueueType.serialBackgroundThread)
  List<StampMsg> queryStamps();

  /// Full metadata for the given source ids.
  @TaskQueue(type: TaskQueueType.serialBackgroundThread)
  List<TrackMsg> queryTracks(List<String> sourceIds);

  /// Start/stop listening for MediaStore changes (reported via
  /// [LibraryFlutterApi.onMediaStoreChanged], debounced).
  void setChangeListening(bool enabled);
}

/// Separate API (and so a separate background queue) so artwork requests
/// never wait behind a library scan.
@HostApi()
abstract class ArtworkHostApi {
  /// Returns a path to a cached, downscaled JPEG of the track's artwork, or
  /// null if it has none. Cached on disk by album id + size.
  @TaskQueue(type: TaskQueueType.serialBackgroundThread)
  String? artworkFor(String trackUri, String albumSourceId, int sizePx);
}

/// Implemented in Dart, called by Kotlin.
@FlutterApi()
abstract class LibraryFlutterApi {
  void onMediaStoreChanged();
}

/// Opens / saves small text files through the system file picker (Storage
/// Access Framework): no storage permission needed, the user picks the place.
@HostApi()
abstract class DocumentsHostApi {
  /// Text of the picked file, or null if the user cancelled.
  @async
  String? openTextDocument(List<String> mimeTypes);

  /// Asks where to save [content]; false if the user cancelled.
  @async
  bool saveTextDocument(String fileName, String mimeType, String content);

  /// Lets the user pick a music folder and keeps read access to it across
  /// restarts. Returns null if cancelled.
  @async
  FolderMsg? addFolder();

  /// System picker for one video (no video permission needed). Null if the
  /// user backed out.
  @async
  VideoMsg? pickVideo();

  /// Folders added with [addFolder] that still have access.
  List<FolderMsg> addedFolders();

  /// Gives up access to a folder; its songs leave the library on next scan.
  void removeFolder(String uri);
}

class FolderMsg {
  FolderMsg(this.uri, this.label);
  String uri;
  String label;
}

class EffectsSupportMsg {
  EffectsSupportMsg(this.surround, this.room);
  bool surround;
  bool room;
}

/// Phone audio effects just_audio doesn't wrap: 3D surround (Virtualizer)
/// and room ambience (PresetReverb), attached to the players' audio sessions.
@HostApi()
abstract class EffectsHostApi {
  /// Applies the effects to exactly these audio sessions (others are
  /// released). [surround] 0–1000 (0 = off); [room] 0 = off, 1–6 =
  /// small room … plate. Returns which effects this phone supports.
  EffectsSupportMsg apply(List<int> sessionIds, int surround, int room);
}

class VideoMsg {
  VideoMsg(this.uri, this.name, this.sizeBytes);
  String uri;
  String name;
  int sizeBytes;
}

class ExtractResultMsg {
  ExtractResultMsg(
    this.uri,
    this.fileName,
    this.folder,
    this.copied,
    this.codec,
  );

  /// MediaStore content:// URI of the new audio file.
  String uri;
  String fileName;

  /// Where it landed, for display (e.g. "Music/Spindle").
  String folder;

  /// True = original audio copied bit for bit; false = converted to AAC.
  bool copied;

  /// Source codec MIME type, e.g. "audio/mp4a-latm".
  String codec;
}

/// Pulls the audio track out of a local video into Music/Spindle.
@HostApi()
abstract class ExtractorHostApi {
  /// Runs on a background thread; progress arrives via
  /// [ExtractorFlutterApi.onProgress]. Throws if the video has no audio, the
  /// job is cancelled, or writing fails.
  @async
  ExtractResultMsg extract(String jobId, String videoUri, String baseName);

  void cancel(String jobId);
}

@FlutterApi()
abstract class ExtractorFlutterApi {
  /// 0.0–1.0, throttled to about one call per percent.
  void onProgress(String jobId, double fraction);
}
