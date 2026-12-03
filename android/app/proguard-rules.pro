# Flutter / audio_service
-keep class com.ryanheise.audioservice.** { *; }
-dontwarn com.ryanheise.audioservice.**

# media_kit (Android-Helper und native Bridge)
-keep class com.alexmercerind.** { *; }
-dontwarn com.alexmercerind.**

# Eigene Klassen (Activity, ContentProvider, Services)
-keep class de.whosaidtim.radiomat.** { *; }

# Flutter-Plugin-MethodChannels
-keepclassmembers class * {
    @io.flutter.plugin.common.MethodCall *;
}
