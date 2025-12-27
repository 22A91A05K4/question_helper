# Keep Flutter classes
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }

# Keep your application class
-keep class com.example.questionhelper.** { *; }  # Replace with your actual package name
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.play.core.** { *; }
# Keep annotations
-keepattributes *Annotation*

# Keep all public classes
-keep public class * {
    public protected *;
}