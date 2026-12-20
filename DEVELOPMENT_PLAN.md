# Development log

## Semester verification 1.2.0+3 ? 20 December 2026

| Requirement | Evidence and status |
|---|---|
| Modules | Guest player search and analytics, teams and scorecards, comparisons and reports work independently of authentication. |
| Cloud database | lib/core/supabase_config.dart accepts a public client key from the login screen or a Dart define. Signed-in Saved includes Save & verify cloud profile, which upserts settings then compares a fresh read under profiles owner RLS. The configured REST endpoint returned HTTP 401 without a key. Project credentials and an authenticated session were unavailable, so live database reads and writes are unverified. |
| Local preferences | Chrome guest favorite survived reload and re-entry. SharedPreferences stores guest preferences, history and theme. |
| Animation and theme | lib/core/design.dart and features/charts.dart provide Material 3, theme switching, onboarding and animated charts. Preview journey passed. |
| Web and Android | Tested the compiled local web app in Chrome at http://127.0.0.1:7357. Searched V. Kohli, opened his profile with 844 appearances and verified Saved after reload. Compared the web index and all 448 shard files byte-for-byte. Android APK verified but adb devices returned no phone. Physical installation and upgrade remain pending. |
| Branding | aapt confirmed PerformanceIQ, launcher resource and version 1.2.0+3. Android Debug v2 signature verified by apksigner. Chrome uses the app icon and title. |

Dart formatting completed. Flutter analyze reported no issues. Flutter test with PREVIEW=true passed 15 tests and Python unittest passed 7. The release APK contains 14,137 player records and 23,646 matches. See docs/release-verification.json. No remote database changes, hosting or deployment.

## 20 December 2026 · worldwide release

Reproduced 357 matches and 460 people with no Kohli in the original asset. The generator rejected all non-T20 input, the old build used only the PSL ZIP and guest search only saw that asset. Supabase credentials are now independent of the optional remote archive.

Downloaded the Cricsheet player register and competition ZIPs, then the all_json.zip archive in resumable ranges. The first integrated snapshot had 14,768 matches. Added the remaining records from the worldwide ZIP and checked equality of the entire source ID set. The 25 wi_ fixtures retain the source string and have a separate negative integer key for the existing match UI. No duplicate source matches were added. Published counts are in docs/coverage.json. Event names include tours and qualifiers. They do not represent a count of unique recurring leagues.

Local storage uses a versioned application asset, with no persisted PSL catalog to migrate. Root metadata is decoded off the UI isolate. Per-player histories are read from one ID-prefix shard, rankings from format-specific files and match detail from a single compressed record. Date and competition filters apply to recorded appearances. A scorecard belongs to the historical archive and is never a live score.

The Flutter SDK and project are on D: while cached plugin sources are on C:. Kotlin's incremental compiler failed to relativize those paths, so android/gradle.properties disables Kotlin incremental compilation. The release runner retains its existing development signing configuration. Recheck signing and hardware behavior before distribution.

### Verification on 20 December 2026

Flutter pub get and dart format succeeded. Flutter analyze found no issues. Flutter test with PREVIEW=true and concurrency 1 passed all 12 tests, including guest search, favorite reload, ODI comparison, team profiles, scorecard and the complete screenshot journey. Python unittest discovery in tools passed all 7 tests. The widget renders are stored in docs/screenshots.

The release build produced build/app/outputs/flutter-apk/app-release.apk, version 1.1.0+2, 215,550,636 bytes. Android apksigner verified APK Signature Scheme v2 with the existing Android Debug certificate. tools/verify_release.py validated all 23,646 scorecard blocks, 14,137 histories, two photo mappings and zero GLBs. APK SHA-256 is `316fe9b790cd7ceef2a93dd95d7b029685d2149d668252485a8fee5f13e78cfa`.

## Historical notes through 19 December 2026

1. Baseline 02cae71. Existing FR01–22 include demo accounts, directories, scorecards, comparisons and pressure metrics. Branch rafay-development carries pre-existing analysis_options.yaml and lockfile. No SRS in checkout. Attachment is the requirements baseline.
2. Restore Android runner separately, resolve dependencies and check Dart. Flutter 3.47.4, Dart 3.13.3. Doctor found no Android SDK. 
3–8. Retain analytics, build Material navigation, authentication, discovery, interactive player assets and rankings.
9–13. Protect private records with RLS, validate imports, implement chronological predictions and grounded reporting. Reduce repeated JSON transfers.
14–15. Check analyzer, unit and widget tests, device layout and launch, then record gaps for every FR. Live verification needs Supabase configuration, data and an Android target.

## Implementation checkpoint
- Phases 1–2. Restored Android in isolation, offline pub get resolved, layout and wicket regressions tested. APK attempt returned No Android SDK.
- Phases 3–6. Material shell, Inter, launch flow, real Supabase Auth integration, guest settings, licensed Babar portrait and optional GLB viewer added. Android camera and auth callback tests pending.
- Phases 7–9. Added profile sections, stats, rankings, scorecard chart, saved reports, administrator validation tool and new SQL migration. Remote rollout pending.
- Phases 10–13. Public PSL archive download completed after retry. Validated 357 records with no validation errors. Replaced provisional 133-match model and snapshot. Python regression trained and evaluated. Local ranking analyst and optional provider edge function integrated. Archive cache and offline bundle available.
- Phases 14–15. Re-run all tests on final snapshot, refresh previews, then check individual FR status. No remote writes.

## Handoff • 19 December 2026
Completed the local verification pass in TESTING.md. The full snapshot contains 357 validated matches, 460 players, and a model with held-out MAE 16.26. The 23 previews include interactive avatar front/back, comparisons, pressure, report and settings. The low-poly renderer and licensed Babar portrait are local. No Android executable was produced. Source inventory is in CHANGES.md.

Next work in order:
1. Install or locate Android tooling and verify native compilation, callback restoration, print/share, external models and performance. Test in staging against the two additive migrations and two distinct accounts. These are external verification gaps.
2. Add numerical fixtures for DNA, clutch and interrupted innings. Extend comprehensive filters and charts, fielding coverage, named roster and saved comparison workflows. Finish light styling and background processing of larger archives.
3. Complete watchlists, profile media, richer dashboard, mobile import/admin history, notifications and privacy controls. Expand language retrieval, validate the Edge Function, and investigate opponent-aware models on future dates.
4. Reconcile REQUIREMENTS_TRACEABILITY.md with the actual SRS when supplied. Keep the pre-existing analyzer change separate. No remote deployment or Git publication has been performed.

## Android build verification (2026-12-19)
The Android SDK is now installed. Explicitly excluded subdomains for both loopback entries to pass release lint. For the Pub cache on C and project on D, used this process-local PowerShell setting before building.

```powershell
$env:GRADLE_OPTS='-Dorg.gradle.project.kotlin.incremental=false'
flutter build apk --release --no-pub
```

Flutter analysis was clean. Flutter tests passed 11 with the optional preview skipped. Python unittest passed 5. Device testing and production signing remain open.

## Supabase tooling

Supabase setup check on 20 December 2026. Installed the project-local Supabase CLI 3.7.0 via npm with a locked dependency. The Flutter SDK package supabase_flutter 2.18.5 was already resolved. The CLI requires sign-in before listing projects. No hosted schema or project changes were made. Flutter analyze passed, 14 Flutter tests passed with the optional preview skipped, and 7 Python tests passed.

20 December 2026 - Updated the Flutter default and importer URL to otwpzuezgnqnjhsurswk.supabase.co. Auth settings returned HTTP 401 without an API key. Flutter analyze clean, 14 tests passed (one optional skip), 7 Python tests passed using build/python-check. Publishable key, hosted schema, login and cloud profile verification remain pending. No deployment.

20 December 2026 - Supabase accepted the bundled project publishable key. Email signup is enabled with confirmation. Fresh-install auth startup passed. Flutter analyze clean, Flutter 15 passed and one optional skip, Python 7 passed. Verified project URL and key in three APK libraries and localhost:7357 web JS (HTTP 200). Profiles API reported PGRST205. PerformanceIQ_setup.sql prepared for manual execution only. Redirect configuration, live sign-in, profile round trip and physical install pending (no adb device).

20 December 2026 - User SQL Editor results confirmed all five tables with RLS enabled. Live anonymous limit=0 GET returned HTTP 200 for cricket_matches, cricket_players, match_lines and player_assets, and expected HTTP 401 (42501) for profiles. Local web returned 200. Authenticated profile save/read and Android installation still pending. No adb device detected.

## Semester demonstration check (20 December 2026)

1. Three non-auth workflows are player exploration and comparison, match browsing and scorecards, and saved favorites and reports. Home links to these workflows.
2. The user's Supabase Table Editor screenshot confirms profiles.settings.players contains ba607b88 (Virat Kohli). The match archive ships locally. The screenshot demonstrates cloud favorites, not a cloud import of the archive.
3. SharedPreferences persists the day setting and guest settings. Demonstrate by changing the theme and reopening the app.
4. AppTheme.build supplies Material 3 ThemeData. Onboarding uses a 950 ms rotation and fade in lib/core/design.dart.
5. Local web returned HTTP 200 at http://127.0.0.1:7357/. No USB phone detected. Run .\tools\install_phone.ps1 from the project root with one authorized Android phone. Check launch, email sign-in, favorite retrieval and app drawer branding.
6. Android 1.2.0+3 has launcher label PerformanceIQ. All five APK icons match the custom cyan chart and cricket ball artwork pixel for pixel. Physical launcher confirmation pending. APK v2 signature verified with the development signing configuration.
7. For the lab, favorite a player on web and verify the same player on the phone using the same account. The presentation itself is pending. Slides deferred by request.

Flutter analysis clean, 7 Python tests passed. tools/verify_release.py checked 14,137 players and 23,646 matches. Current APK digest in docs/release-verification.json supersedes earlier hashes.

20 December 2026 - Physical installation supersedes pending notes above. USB install succeeded on Android model 24117RN76G. Installed PerformanceIQ 1.2.0 (3). Launcher resolved .MainActivity. Explicit cold start returned Status ok in 1435 ms and foreground activity confirmed. Updated tools/install_phone.ps1 to use this explicit component. APK label and icons verified earlier, phone launcher appearance not visually inspected. Local web HTTP 200. Flutter analysis clean, 15 Flutter tests passed with one optional skip, 7 Python tests passed.

VS Code classroom demo - Open the project folder and press F5 with PerformanceIQ - Live Demo (Chrome). Equivalent Flutter CLI launch verified at http://127.0.0.1:7358/ with HTTP 200 and successful Supabase initialization. Test run stopped to free the port. Use an already confirmed account. Email callbacks are configured separately for port 7357. Flutter analysis clean, 15 Flutter tests passed (one skip), 7 Python tests passed.

Presentation requirement 8 - presentation/PerformanceIQ.pptx contains a project introduction, a class diagram, a Supabase ERD and the pubspec.yaml dependencies. Roman Urdu speaker notes accompany all four slides.
