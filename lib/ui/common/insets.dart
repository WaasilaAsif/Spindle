import 'package:material_ui/material_ui.dart';

/// Bottom padding that clears the system navigation bar. Android 15+ draws
/// apps edge-to-edge, so content must pad itself; [extra] adds breathing room
/// (and later the mini-player height).
double bottomInset(BuildContext context, {double extra = 24}) =>
    MediaQuery.viewPaddingOf(context).bottom + extra;
