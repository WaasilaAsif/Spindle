import 'package:material_ui/material_ui.dart';

/// Bottom padding that clears the system navigation bar. Android 15+ draws
/// apps edge-to-edge, so content must pad itself; [extra] adds breathing room
/// (and later the mini-player height).
/// Height of one line per style at the user's font size — for fixed-height
/// cells (grid items, cards) that hold text.
double textLinesHeight(BuildContext context, List<TextStyle?> styles) {
  final scaler = MediaQuery.textScalerOf(context);
  var h = 0.0;
  for (final s in styles) {
    final p = TextPainter(
      text: TextSpan(text: 'Ag', style: s),
      textScaler: scaler,
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    h += p.height;
    p.dispose();
  }
  return h.ceilToDouble();
}

double bottomInset(BuildContext context, {double extra = 24}) =>
    MediaQuery.paddingOf(context).bottom + extra;
