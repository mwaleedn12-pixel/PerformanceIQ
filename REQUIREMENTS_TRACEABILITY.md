# Traceability

Basis: the 44 functional requirements and supporting constraints in PerformanceIQ_SRDS_SRS.docx. Status refers to the delivered scope and records limitations even where an earlier commit described a feature as done. FR-25 covers one historical model and remains subject to the documented training-data limits.

Dart paths are relative to lib with .dart omitted. MainActivity.kt is under android/app/src/main/kotlin/com/performanceiq/performance_iq. Migrations live under supabase/migrations. Local means no remote credentials are required for the core path. PSL means the bundled archive, independent of the configured backend.

A = test/app_test.dart, R = test/archive_test.dart, P = test/preview_test.dart, M = tools/test_pipeline.py and historical evaluation, D = tools/test_dataset.py. Preview coverage exercises navigation and rendering. It does not verify numerical correctness or device behavior.

| Requirement | Status | Sources | Checks | Dependencies | Remaining work |
|---|---|---|---|---|---|
| FR-01 Account and Authentication | Blocked by external configuration | main, core/account | A P | Auth, email | Test real sign-in, restoration and recovery links |
| FR-02 User Profile | Partially implemented | main, core/account | A P | profiles | Test account sync, add profile pictures and privacy options |
| FR-03 Home Dashboard | Partially implemented | main | P | Local, recent match metadata | Adds selectable 5/10/20-match team form, win-loss markers and team selection; a dashboard carousel and wider personalization remain |
| FR-04 Player Directory | Partially implemented | main, models/player_record | P | Local | Expand aliases and metadata, sort UI |
| FR-05 Player Profile | Partially implemented | player_profile_screen, features/showcase | A P R | Local | More licensed photos, additional context filters, device profiling |
| FR-06 Batting Analytics | Partially implemented | player_profile_screen | A R | Local | Check rare dismissals across every screen |
| FR-07 Bowling Analytics | Partially implemented | player_profile_screen | A | Local | Reconcile all legacy formulas with imported lines |
| FR-08 Fielding Analytics | Partially implemented | player_profile_screen | A | Local | Extend run-out and substitute fixtures |
| FR-09 Recent Form | Implemented for runs, wickets and rates | player_profile_screen | P | Local | Custom 5/10/15/20 match windows chart runs, credited wickets, batting strike rate and bowling economy; missing appearances plot as zero |
| FR-10 Consistency Index | Implemented but unverified | player_profile_screen, tools/bundle.py | P screen | Local | Hand-calculated variance tests, unify sample rules |
| FR-11 Player Performance DNA | Implemented with normalized profile chart | player_profile_screen | P screen | Local | Adds five-axis normalized radar for batting average, strike rate, boundary share, bowling economy and fielding; absent data leaves axes empty |
| FR-12 Team Directory and Profile | Partially implemented | team_profile_screen, main, core/team_mark | R | Local | Theme-aware acronym badges identify teams in directory/profile; official emblems and deeper historical roster context remain |
| FR-13 Team Analytics | Partially implemented | team_profile_screen | R | Local | Filtered team profile includes venue records and an interactive 5/10/20-match runs-scored/conceded trend; broader opponent and phase breakdowns remain |
| FR-14 Match Directory and Match Details | Partially implemented | match_detail_screen, features/charts | P | Local | Scorecards include partnerships and cumulative innings worm; phase boundaries scale to the match's scheduled overs for shortened formats, with outcome validation remaining |
| FR-15 Historical Statistics | Partially implemented | main, models/match_record, 202612220001_match_directory_lineups | P search | Local, Supabase migration | Remote match listing now paginates 500-row pages and searches player lineups through a lightweight security-invoker view; apply the migration before live verification |
| FR-16 Player Comparison | Implemented with pressure proxy | player_comparison_screen | P | Local | Normalized six-axis radar and format/period-filtered final-five-over batting/bowling outputs; close-chase-specific pressure remains unmodelled |
| FR-17 Team Comparison | Partially implemented | team_comparison_screen | P | Local | Adds a normalized five-axis team radar for win rate, runs scored/conceded and wickets taken/lost; historical trend charts remain |
| FR-18 Head-to-Head | Implemented but unverified | team_comparison_screen | R P | Local | Validate filtered head-to-head totals |
| FR-19 Batter vs Bowler Matchup | Implemented but unverified | batter_bowler_matchup_screen | P | Local | Add scoring edge-case assertions |
| FR-20 Match Phase Analytics | Partially implemented | match_detail_screen | A P | Local | Verify custom phase boundaries and shortened matches |
| FR-21 Pressure Performance | Implemented but unverified | pressure_performance_screen | P | Local | Test each rule boundary with fixtures |
| FR-22 Clutch and Critical Contribution | Implemented but unverified | pressure_performance_screen | P screen | Local | Validate contribution estimates against independent examples |
| FR-23 Rankings and Leaderboards | Implemented but unverified | features/lab, core/local, 202612200001_rankings_filters | None this change | Local, Supabase migrations | Apply migrations and verify online season, tournament, date, metric and sample filters against known results |
| FR-24 Search and Filters | Implemented but unverified | main, features/lab | None this change | Local, imported directories | Verify combined searches against imported aliases and mixed filter selections |
| FR-25 Performance Predictions | Completed and tested | ml/train_model.py, features/forecast | M P | PSL | Test future seasons, add context features |
| FR-26 Prediction Explanation | Implemented for current model | features/forecast | P | PSL | Displays recent-form input, its model contribution, and the baseline; venue and opponent are not modeled |
| FR-27 What-if Simulator | Implemented for trained context | features/forecast, ml/train_model.py | P screen, M | PSL | Venue/opponent adjustments learned from training-only residuals with minimum five examples and shown as selectable scenarios; held-out context MAE recorded, live future seasons remain unverified |
| FR-28 Team Combination Analyzer | Implemented for local selection | features/scouting, core/account | P screen | PSL, local/profile storage | XI roles persist by player ID and restore on revisit; full tactical constraints and server sync checks remain |
| FR-29 Opponent Weakness Finder | Implemented with sample limits | features/scouting | P screen | PSL | Shows opponent phase run rates from bundled ball-by-ball data; minimum 3 matches and 18 legal balls per phase |
| FR-30 Player Similarity Finder | Implemented but unverified | features/scouting | P screen | PSL | Uses scaled batting profile distance and optionally includes economy/wicket rate when both players have 100+ legal balls; numerical fixtures remain |
| FR-31 Benchmarking | Implemented but unverified | features/scouting | P screen | PSL | Offers all-player, batter, bowler, and all-rounder cohorts with tie-aware mid-rank percentiles; numerical checks remain |
| FR-32 CSV and Excel Data Import | Partially implemented | tools/dataset.py | D | Python, openpyxl, service key for uploads | CSV/XLSX mappings now report missing columns and available headers; desktop-only workflow and end-to-end upload remain |
| FR-33 Data Cleaning and Validation | Partially implemented | tools/dataset.py, tools/import_cricsheet.py | D M | Python | Optional CSV error report records rejected row numbers and reasons; broader schemas and validation history remain |
| FR-34 Auto Analytics Generation | Partially implemented | tools/lines.py, tools/bundle.py, migrations | M R | Python, SQL | Test reimports against staging |
| FR-35 AI Match Report | Implemented with optional provider | features/lab, match_detail_screen, supabase/functions/analyst | A P | Local, optional configured AI | Report dialog can request a grounded AI summary; enable provider secrets and AI_ENABLED, then verify live |
| FR-36 AI Sports Analyst Chat | Partially implemented | features/lab, features/scouting, supabase/functions/analyst, 202612210001_analyst_daily_quota | P R | Local, optional AI | Local retrieval now answers player facts, leaderboard metrics and team records; daily quota/provider validation included, broader retrieval and live provider verification remain |
| FR-37 Saved Reports | Implemented with atomic profile merge | features/lab, core/account, 202612210002_atomic_saved_reports | P | Local, profiles | Save, rename and deletion use a row-locked RPC to preserve other settings and reject duplicate titles; apply migration and verify multi-device behavior |
| FR-38 Report Export and Sharing | Implemented but unverified | features/lab, MainActivity.kt | P dialog | Android | Verify print to PDF and share sheet on device |
| FR-39 Favorites and Watchlist | Implemented locally | main, core/account | A P | Local, profiles | Dedicated watchlist screen manages followed players and teams; player IDs are persisted alongside legacy names |
| FR-40 Notifications | Implemented in-app | main | P settings | Local, remote match metadata | Followed-team alerts show unread count, mark-read state and empty state; background push is not configured |
| FR-41 Admin Data Management | Partially implemented | features/curator, migrations | None | Supabase curator | Curator can edit player role, country, batting style and bowling style; broader match/data management remains |
| FR-42 Data Source and Freshness | Partially implemented | main, player_profile_screen, team_profile_screen, models/match_record, features/curator, migrations | None | Supabase coverage view | Home, player profile, team profile and match rows display import freshness where supplied; apply the coverage migration and verify remaining remote screens |
| FR-43 Error and Empty States | Partially implemented | main, match_detail_screen, core/archive | A P | Local | Shared archive fallback now raises an app-wide offline banner; match directory and scorecard also label bundled data. Verify remaining error paths and recovery states |
| FR-44 Settings | Partially implemented | main, core/design, core/account, analytics screens | P | Local, profiles | Theme-aware surfaces cover charts, comparisons, profiles, pressure, match details, dashboard form, and player/team/match directory rows; additional fixed-color widgets remain |

## Android packaging evidence (2026-12-19)
Built `build/app/outputs/flutter-apk/app-release.apk`. Android aapt confirmed com.performanceiq.performance_iq 1.0.0 (1) for arm64-v8a, armeabi-v7a and x86_64. Android apksigner verified the debug signature. APK SHA-256 is `2CCA5C1CFF75D0807F7275B1028A5A09BF91F432F16B612862A0D1EBE45964D9`.
