# Keep Flutter and Supabase/HTTP serialization models intact under R8
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class com.fitmeai.app.** { *; }
-dontwarn java.lang.invoke.*
