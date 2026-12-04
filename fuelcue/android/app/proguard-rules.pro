# R8 keep rules for FuelCue's release build (see build.gradle.kts).
#
# Checked against each plugin's Android sources in the pub cache:
# - The Flutter Gradle plugin adds flutter_proguard_rules.pro, which keeps
#   every FlutterPlugin implementation.
# - jni and jni_flutter, and android_file_picker, ship consumer rules.
# - Tink (flutter_secure_storage) and Gson (flutter_local_notifications)
#   ship their own rules inside their AARs.
# - MainActivity, RideService and the notification ActionBroadcastReceiver
#   are named in the manifest, which keeps them.
# - Method-channel names are strings and are not touched by R8.

# flutter_local_notifications turns its notification models into JSON with
# Gson, by reflection, and back (scheduled and cached notifications). Its
# README says Gson's bundled rules cover this from v19; keeping the models
# whole as well costs a few kilobytes and removes the doubt.
-keep class com.dexterous.flutterlocalnotifications.models.** { *; }
