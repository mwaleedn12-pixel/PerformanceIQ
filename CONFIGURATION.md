# Launch PerformanceIQ

Use Flutter 3.47.4 stable with its Dart 3.13.3 SDK. The resolved packages need Dart 3.13. JDK 17 and Android SDK tools are required for Android. In Android Studio install the SDK platform requested by Gradle, platform tools, cmdline tools and an emulator image, or connect a phone with USB debugging enabled. Only accept licenses you are authorized to accept.

```powershell
Set-Location 'D:\app project\PerformanceIQ'
flutter doctor -v
flutter devices
flutter pub get
flutter run
```

With one Android device connected, Continue as guest uses bundled PSL data. If there are multiple targets add `-d <android-device-id>`. There is no web runner. For the remote archive, use a project whose migrations you have reviewed.

```powershell
flutter run --dart-define=SUPABASE_URL=https://PROJECT.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
```

The client reads Dart defines. It does not parse .env. Only a publishable key belongs in client configuration. The original URL remains the default. Never pass a service secret to Flutter. See SUPABASE_SETUP.md and AI_SETUP.md. Android uses performanceiq://auth and allows cleartext only for local model rendering. The Android namespace is com.performanceiq.performance_iq. Configure production signing before publishing.

## Preview without an Android device
Run `flutter test --no-pub --dart-define=PREVIEW=true -r expanded` after pub get. Find Flutter widget renders in docs/screenshots. These are rendered by the test engine at 390 × 844 logical pixels. They do not verify device-specific behavior. See TESTING.md.
