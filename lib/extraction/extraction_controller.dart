import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:uuid/uuid.dart';

import '../app/providers.dart';
import '../domain/extraction/naming.dart';
import '../platform/library_api.g.dart';

/// What the Extract audio screen shows.
sealed class ExtractionState {
  const ExtractionState();
}

class ExtractionIdle extends ExtractionState {
  const ExtractionIdle();
}

class ExtractionRunning extends ExtractionState {
  const ExtractionRunning(this.jobId, this.videoName, this.progress);
  final String jobId;
  final String videoName;

  /// 0–1; stays 0 for videos that don't report a length.
  final double progress;
}

class ExtractionDone extends ExtractionState {
  const ExtractionDone(this.videoName, this.result);
  final String videoName;
  final ExtractResultMsg result;
}

class ExtractionFailed extends ExtractionState {
  const ExtractionFailed(this.videoName, this.message);
  final String videoName;
  final String message;
}

/// One extraction at a time. Not autoDispose, so a job keeps going (and its
/// result stays) when you leave the screen.
class ExtractionController extends Notifier<ExtractionState>
    implements ExtractorFlutterApi {
  final _api = ExtractorHostApi();

  @override
  ExtractionState build() {
    // Kotlin calls onProgress on this object.
    ExtractorFlutterApi.setUp(this);
    ref.onDispose(() => ExtractorFlutterApi.setUp(null));
    return const ExtractionIdle();
  }

  @override
  void onProgress(String jobId, double fraction) {
    final s = state;
    if (s is ExtractionRunning && s.jobId == jobId) {
      state = ExtractionRunning(jobId, s.videoName, fraction);
    }
  }

  Future<void> pickAndExtract() async {
    if (state is ExtractionRunning) return;
    final video = await ref.read(documentsApiProvider).pickVideo();
    if (video == null) return;

    // Android 8–9 need storage permission to write to Music/.
    if (await ref.read(libraryApiProvider).sdkInt() < 29 &&
        !(await Permission.storage.request()).isGranted) {
      state = ExtractionFailed(
        video.name,
        'Spindle needs storage access to save into Music/Spindle.',
      );
      return;
    }

    final id = const Uuid().v4();
    state = ExtractionRunning(id, video.name, 0);
    try {
      final r = await _api.extract(id, video.uri, audioBaseName(video.name));
      state = ExtractionDone(video.name, r);
      // The ContentObserver would notice too; this makes it show up sooner.
      ref.read(indexerProvider).scan();
    } on PlatformException catch (e) {
      state = e.code == 'cancelled'
          ? const ExtractionIdle()
          : ExtractionFailed(
              video.name,
              e.message ?? "Couldn't extract the audio.",
            );
    }
  }

  void cancel() {
    final s = state;
    if (s is ExtractionRunning) _api.cancel(s.jobId);
  }

  void reset() {
    if (state is! ExtractionRunning) state = const ExtractionIdle();
  }
}

final extractionProvider =
    NotifierProvider<ExtractionController, ExtractionState>(
      ExtractionController.new,
    );
