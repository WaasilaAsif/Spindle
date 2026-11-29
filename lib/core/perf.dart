import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';

/// Lightweight performance markers.
///
/// Each mark logs elapsed time since process start (`[perf] first-frame +412ms`)
/// and drops an instant event on the Dart timeline, so the same marks show up
/// in DevTools / `flutter run --profile --trace-startup` traces.
abstract final class Perf {
  static final _sw = Stopwatch()..start();
  static final marks = <String, int>{};

  static void mark(String name) {
    final ms = _sw.elapsedMilliseconds;
    marks[name] = ms;
    developer.Timeline.instantSync('spindle:$name');
    if (kDebugMode || kProfileMode) {
      debugPrint('[perf] $name +${ms}ms');
    }
  }
}
