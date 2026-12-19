# Verification record • 19 December 2026

Flutter stable 3.47.4, Dart 3.13.3. `flutter doctor -v` found no Android SDK, Android devices or AVDs. Windows desktop tooling is also incomplete. Chrome and Edge are present, but this project targets Android and uses dart:io.

| Command | Result |
|---|---|
| flutter pub get --offline | Dependencies resolved after downloading the three new Flutter packages |
| dart format lib test | Ran successfully |
| flutter analyze --no-pub | No issues found |
| flutter test --no-pub --dart-define=PREVIEW=true -r expanded | 12 passed including the preview journey |
| python -m unittest discover -s tools -v | 5 passed using the local Python runtime |
| python tools/dataset.py psl_json.zip | 357 valid records, 0 validation errors |
| flutter build apk --debug --no-pub | Failed before compilation because no Android SDK was found |

The local Windows python command is a Store alias, so the checks used the installed Codex Python interpreter. With standard Python install tools/requirements.txt first. The preview flag writes PNG files under docs/screenshots. Without the flag the preview journey is skipped. The 23 renders exercise 390 × 844 logical pixels. A separate navigation test uses 360 × 780. They do not verify Android platform channels, WebView, APK signing or physical touch performance.

The tests cover scoring and extras, imports, dates and duplicates, chronological learning, guest persistence, validation, navigation, search and empty results, rankings, direct meetings, report generation, model headers and interaction. Flutter and Python batting results agree for the shipped 110 Babar Azam appearances. The preview opens the pressure, matchup, team, scorecard and scouting screens. Dedicated numeric rule tests for those paths remain incomplete.

## Device acceptance checklist

- Install Android SDK and connect an API-compatible phone. Run flutter doctor -v, flutter devices, flutter run and flutter build apk --debug.
- Verify rotation, pinch, fullscreen, low-memory resume, real status bar and keyboard in portrait and landscape. Exercise larger text and both themes.
- With a staging Supabase instance verify account confirmation, cold recovery links, token refresh, ownership isolation, logout, empty tables, blocked requests and concurrent saves.
- Test print to PDF, sharing, report rename and delete, optional AI failure, and asset loading on Android. Check screenshots against device output.
- Reimport a subset into staging after a complete dataset and verify totals. Do not test destructive migration scenarios against production.
