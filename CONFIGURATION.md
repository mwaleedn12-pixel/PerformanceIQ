# Launch PerformanceIQ

Use Flutter 3.47.4 stable with its Dart 3.13.3 SDK. The resolved packages need Dart 3.13. JDK 17 and Android SDK tools are required for Android. In Android Studio install the SDK platform requested by Gradle, platform tools, cmdline tools and an emulator image, or connect a phone with USB debugging enabled. Only accept licenses you are authorized to accept.

```powershell
Set-Location 'D:\app project\PerformanceIQ'
flutter doctor -v
flutter devices
flutter pub get
flutter run
```

With one Android device connected, Continue as guest uses the bundled worldwide index. If there are multiple targets add `-d <android-device-id>`. For Chrome use the web instructions below. Sign-in works independently of the local cricket archive. The optional legacy remote archive requires an additional --dart-define=REMOTE_ARCHIVE=true and a populated, migrated project. It can be incomplete.

```powershell
flutter run --dart-define=SUPABASE_URL=https://PROJECT.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
```

The client reads Dart defines. It does not parse .env. Only a publishable key belongs in client configuration. The original URL remains the default. Never pass a service secret to Flutter. See SUPABASE_SETUP.md and AI_SETUP.md. Android uses performanceiq://auth and blocks cleartext traffic. The Android namespace is com.performanceiq.performance_iq. Configure production signing before publishing.

## Preview without an Android device
Run `flutter test --no-pub --dart-define=PREVIEW=true -r expanded` after pub get. Find Flutter widget renders in build/screenshots. These are rendered by the test engine at 390 × 844 logical pixels. They do not verify device-specific behavior. See TESTING.md.

## Chrome classroom demo

Run `flutter run -d chrome --web-hostname 127.0.0.1 --web-port 7357` from the project folder when the local port is free. To serve the compiled release, run `flutter build web --release --no-web-resources-cdn`, then `python -m http.server 7357 --bind 127.0.0.1 --directory build/web`. Open http://127.0.0.1:7357/ in Chrome. Keep the same browser and origin for guest preferences. The browser needs the local server to fetch uncached files. No public hosting is required.

## Cloud demonstration

Use Connect Supabase on the login screen with the matching project publishable key. The client checks the Auth settings endpoint before saving the public key on this device. Never enter a secret or service role key. The compiled URL determines the destination. For password recovery and signup confirmations allow the web origin in the project redirect settings. Sign in with an authorized test account, star a player, then open Saved and select Save & verify cloud profile. The success message requires a matching read from the profiles table. Guest favorites remain separate from signed-in accounts.
