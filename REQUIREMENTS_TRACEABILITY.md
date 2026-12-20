# Traceability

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

## Worldwide release 1.1.0+2

This section supersedes the earlier PSL-only and 3D requirements below.

| Area | Evidence | Scope |
|---|---|---|
| Global coverage | tools/bundle.py, assets/league.gz, assets/cards, docs/coverage.json | All 23,646 distinct source match IDs in the downloaded Cricsheet all_json.zip, 14,137 player IDs, 11,008 international matches, 4,813 women's matches. The source README lists 388 withheld fixtures. |
| Search and identity | models/player_record.dart, test/archive_test.dart | All 21 requested names, initials, punctuation, countries and franchise memberships. Register aliases and selected ID-based expansions. |
| Guest and persistence | main.dart, core/account.dart, test/app_test.dart | No login required. Saved IDs are reloaded from mocked preferences. Legacy unambiguous names are mapped to IDs. |
| Player details | features/career.dart, tools/test_bundle.py | Six tabs, separate innings milestones, event subsets, per-format tables, recent appearances, fixed T20 batting phases, partial host-city mapping. Pressure module uses up to 12 recent games. |
| Team and match views | team_profile_screen.dart, match_detail_screen.dart, test/world_test.dart | India, Pakistan and ODI scorecard widgets, named fielding contributions, team leaders and wicket falls. |
| Comparison and ranking | features/career.dart, features/lab.dart, team_comparison_screen.dart | Player and team filters, opposing appearances and format-specific rankings. The ODI widget test selects Kohli and Azam. |
| UI and assets | core/design.dart, features/showcase.dart, PLAYER_ASSETS.md | Inter, Material 3, light and dark, two portraits, initials fallback. Removed viewer, mesh renderer, generic kits and dependency. Kept the historical forecast. |
| Distribution | tools/verify_release.py, docs/release-verification.json | APK content checks cover player-index alignment, compressed match blocks, aggregate runs and wickets, registry and absence of GLBs. Debug signing is for local assessment. |

The SDK has no complete Android system image or attached ADB device. Physical install, upgrade, Android sharing, live Supabase authentication and hosted services remain unverified. No deployment or remote write was performed.

### Verification on 20 December 2026

Flutter pub get and dart format succeeded. Flutter analyze found no issues. Flutter test with PREVIEW=true and concurrency 1 passed all 12 tests, including guest search, favorite reload, ODI comparison, team profiles, scorecard and the complete screenshot journey. Python unittest discovery in tools passed all 7 tests. The widget renders are stored in docs/screenshots.

The release build produced build/app/outputs/flutter-apk/app-release.apk, version 1.1.0+2, 215,550,636 bytes. Android apksigner verified APK Signature Scheme v2 with the existing Android Debug certificate. tools/verify_release.py validated all 23,646 scorecard blocks, 14,137 histories, two photo mappings and zero GLBs. APK SHA-256 is `316fe9b790cd7ceef2a93dd95d7b029685d2149d668252485a8fee5f13e78cfa`.

## Historical notes through 19 December 2026


Basis: the 44 requirements in the attached implementation brief. The referenced SRS document was absent. Status refers to the delivered scope and records limitations even where the original commit said a feature was done. Completed and tested for FR-25 covers one historical model, as prioritized in the brief.

Dart paths are relative to lib with .dart omitted. MainActivity.kt is under android/app/src/main/kotlin/com/performanceiq/performance_iq. Migrations live under supabase/migrations. Local means no remote credentials are required for the core path. PSL means the bundled archive, independent of the configured backend.

A = test/app_test.dart, R = test/archive_test.dart, P = test/preview_test.dart, M = tools/test_pipeline.py and historical evaluation, D = tools/test_dataset.py. Preview coverage exercises navigation and rendering. It does not verify numerical correctness or device behavior.

| Requirement | Status | Sources | Checks | Dependencies | Remaining work |
|---|---|---|---|---|---|
| FR-01 Account and Authentication | Blocked by external configuration | main, core/account | A P | Auth, email | Test real sign-in, restoration and recovery links |
| FR-02 User Profile | Partially implemented | main, core/account | A P | profiles | Test account sync, add profile pictures and privacy options |
| FR-03 Home Dashboard | Partially implemented | main | P | Local | Add trends and carousel, broader personalization |
| FR-04 Player Directory | Partially implemented | main, models/player_record | P | Local | Expand aliases and metadata, sort UI |
| FR-05 Player Profile | Partially implemented | player_profile_screen, features/showcase, features/mesh | A P R | Local | More licensed photos, additional context filters, device profiling |
| FR-06 Batting Analytics | Partially implemented | player_profile_screen | A R | Local | Check rare dismissals across every screen |
| FR-07 Bowling Analytics | Partially implemented | player_profile_screen | A | Local | Reconcile all legacy formulas with imported lines |
| FR-08 Fielding Analytics | Partially implemented | player_profile_screen | A | Local | Extend run-out and substitute fixtures |
| FR-09 Recent Form | Partially implemented | player_profile_screen | P | Local | Custom windows and interactive rate trends |
| FR-10 Consistency Index | Implemented but unverified | player_profile_screen, tools/bundle.py | P screen | Local | Hand-calculated variance tests, unify sample rules |
| FR-11 Player Performance DNA | Partially implemented | player_profile_screen | P screen | Local | Add normalized radar chart |
| FR-12 Team Directory and Profile | Partially implemented | team_profile_screen, main | R | Local | Team emblems and historical roster enrichment |
| FR-13 Team Analytics | Partially implemented | team_profile_screen | R | Local | Venue splits, interactive trends |
| FR-14 Match Directory and Match Details | Partially implemented | match_detail_screen, features/charts | P | Local | Partnerships, worm and shortened-game validation |
| FR-15 Historical Statistics | Partially implemented | main, models/match_record | P search | Local | Remote lineup search and pagination |
| FR-16 Player Comparison | Partially implemented | player_comparison_screen | P | Local | Comparative pressure and radar views |
| FR-17 Team Comparison | Partially implemented | team_comparison_screen | P | Local | Historical comparison charts |
| FR-18 Head-to-Head | Implemented but unverified | team_comparison_screen | R P | Local | Validate filtered head-to-head totals |
| FR-19 Batter vs Bowler Matchup | Implemented but unverified | batter_bowler_matchup_screen | P | Local | Add scoring edge-case assertions |
| FR-20 Match Phase Analytics | Partially implemented | match_detail_screen | A P | Local | Verify custom phase boundaries and shortened matches |
| FR-21 Pressure Performance | Implemented but unverified | pressure_performance_screen | P | Local | Test each rule boundary with fixtures |
| FR-22 Clutch and Critical Contribution | Implemented but unverified | pressure_performance_screen | P screen | Local | Validate contribution estimates against independent examples |
| FR-23 Rankings and Leaderboards | Partially implemented | features/lab, core/local, features/scouting | R P | Local, RPC | Season, tournament and sample controls, podium |
| FR-24 Search and Filters | Partially implemented | main | P | Local | Expand player aliases, suggestions and sorting |
| FR-25 Performance Predictions | Completed and tested | ml/train_model.py, features/forecast | M P | PSL | Test future seasons, add context features |
| FR-26 Prediction Explanation | Partially implemented | features/forecast | P | PSL | Show additional factors when modeled |
| FR-27 What-if Simulator | Partially implemented | features/forecast | P screen | PSL | Add opponent and venue inputs after training |
| FR-28 Team Combination Analyzer | Partially implemented | features/scouting | P screen | PSL | Add roles, eligibility and lineup persistence |
| FR-29 Opponent Weakness Finder | Partially implemented | features/scouting | P screen | PSL | Add phase-specific weaknesses |
| FR-30 Player Similarity Finder | Implemented but unverified | features/scouting | P screen | PSL | Test scaled distances and expand metrics |
| FR-31 Benchmarking | Implemented but unverified | features/scouting | P screen | PSL | Test ties and additional cohorts |
| FR-32 CSV and Excel Data Import | Partially implemented | tools/dataset.py | D | Python, openpyxl, service key for uploads | Desktop only, verify end-to-end upload |
| FR-33 Data Cleaning and Validation | Partially implemented | tools/dataset.py, tools/import_cricsheet.py | D M | Python | Broader schemas and validation history |
| FR-34 Auto Analytics Generation | Partially implemented | tools/lines.py, tools/bundle.py, migrations | M R | Python, SQL | Test reimports against staging |
| FR-35 AI Match Report | Partially implemented | features/lab, match_detail_screen | A P | Local | Statistical reports only, add optional AI narrative |
| FR-36 AI Sports Analyst Chat | Partially implemented | features/lab, supabase/functions/analyst | P R | Local, optional AI | General retrieval, quotas and provider validation |
| FR-37 Saved Reports | Partially implemented | features/lab, core/account | P | Local, profiles | Test rename, deletion, cross-device conflict handling |
| FR-38 Report Export and Sharing | Implemented but unverified | features/lab, MainActivity.kt | P dialog | Android | Verify print to PDF and share sheet on device |
| FR-39 Favorites and Watchlist | Partially implemented | main, core/account | A P | Local, profiles | Dedicated watchlist, stable ID migration |
| FR-40 Notifications | Partially implemented | main | P settings | Local | Home alerts for followed teams, no background push |
| FR-41 Admin Data Management | Partially implemented | features/curator, migrations | None | Supabase curator | Role editing and coverage only, expand management |
| FR-42 Data Source and Freshness | Partially implemented | main, features/curator | P | Local, SQL | Show import timestamps throughout remote UI |
| FR-43 Error and Empty States | Partially implemented | main, features/showcase, core/archive | A P | Local | Offline failover for configured remote and broad fault tests |
| FR-44 Settings | Partially implemented | main, core/design | P | Local | Complete light styling across analytics and privacy settings |

## Android packaging evidence (2026-12-19)
Built `build/app/outputs/flutter-apk/app-release.apk`. Android aapt confirmed com.performanceiq.performance_iq 1.0.0 (1) for arm64-v8a, armeabi-v7a and x86_64. Android apksigner verified the debug signature. APK SHA-256 is `2CCA5C1CFF75D0807F7275B1028A5A09BF91F432F16B612862A0D1EBE45964D9`.

## Cloud requirement follow-up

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
