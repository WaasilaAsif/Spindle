# R8 rules for Spindle's release build. Flutter and the plugins ship their own
# rules; these only cover gaps.

# Flutter's engine references Play Core (deferred components), which Spindle
# doesn't include.
-dontwarn com.google.android.play.core.**

# Keep line numbers so crash stack traces from testers are readable.
-keepattributes SourceFile,LineNumberTable
-renamesourcefileattribute SourceFile
