# R8 keep rules for LULAMA release builds.
# Flutter, just_audio, audio_service and the other plugins ship their own
# consumer rules; these cover LULAMA's own native code.

# MainActivity, the home-screen widgets and their action receiver are created
# by Android from the manifest (kept automatically), and talk to Dart through
# method channels by string names. Keep them whole so nothing they use is
# renamed or removed.
-keep class com.lulama.lulama.** { *; }

# audio_service's media session and notification classes are looked up by name.
-keep class com.ryanheise.audioservice.** { *; }

# Flutter's deferred-components support references Play Core classes that
# LULAMA doesn't use (no dynamic feature modules).
-dontwarn com.google.android.play.core.**
