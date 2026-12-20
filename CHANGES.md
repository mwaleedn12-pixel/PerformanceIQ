# Local review inventory

Starting point: branch `rafay-development` at `b243f97`, fetched from `origin`. The player profile 3D viewer and its GLB assets were removed per project direction. Photos, profile statistics and prediction features remain.

Before the requested branch update, `main` was at `02cae71` with uncommitted changes. Those changes were preserved in local Git stashes and are not included in this feature change. The dependency lockfile now reflects the 3D package removal.

## Modified tracked files

- `.env.example`
- `.gitignore`
- `README.md`
- `analysis_options.yaml` (pre-existing only)
- `lib/batter_bowler_matchup_screen.dart`
- `lib/core/supabase_config.dart`
- `lib/main.dart`
- `lib/match_detail_screen.dart`
- `lib/models/match_record.dart`
- `lib/player_comparison_screen.dart`
- `lib/player_profile_screen.dart`
- `lib/pressure_performance_screen.dart`
- `lib/team_comparison_screen.dart`
- `lib/team_profile_screen.dart`
- `pubspec.yaml`
- `tools/import_cricsheet.py`

## Updated untracked dependency lock

- `pubspec.lock`

## Created files

- `AGENTS.md`
- `AI_SETUP.md`
- `ANALYTICS_FORMULAS.md`
- `ARCHITECTURE.md`
- `CHANGES.md`
- `CONFIGURATION.md`
- `DATABASE.md`
- `DEVELOPMENT_PLAN.md`
- `FINAL_PROJECT_STATUS.md`
- `ML_SETUP.md`
- `PLAYER_ASSETS.md`
- `REQUIREMENTS_TRACEABILITY.md`
- `SUPABASE_SETUP.md`
- `TESTING.md`
- `USER_GUIDE.md`
- `VIVA_QUESTIONS.md`
- `android/.gitignore`
- `android/app/build.gradle.kts`
- `android/app/src/debug/AndroidManifest.xml`
- `android/app/src/main/AndroidManifest.xml`
- `android/app/src/main/kotlin/com/performanceiq/performance_iq/MainActivity.kt`
- `android/app/src/main/res/drawable-v21/launch_background.xml`
- `android/app/src/main/res/drawable/launch_background.xml`
- `android/app/src/main/res/mipmap-hdpi/ic_launcher.png`
- `android/app/src/main/res/mipmap-mdpi/ic_launcher.png`
- `android/app/src/main/res/mipmap-xhdpi/ic_launcher.png`
- `android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png`
- `android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png`
- `android/app/src/main/res/values-night/styles.xml`
- `android/app/src/main/res/values/styles.xml`
- `android/app/src/main/res/xml/network_security_config.xml`
- `android/app/src/profile/AndroidManifest.xml`
- `android/build.gradle.kts`
- `android/gradle.properties`
- `android/gradle/wrapper/gradle-wrapper.properties`
- `android/settings.gradle.kts`
- `assets/Inter.ttf`
- `assets/OFL.txt`
- `assets/images/players/babar.png`
- `assets/images/players/registry.json`
- `assets/league.gz`
- `assets/models/forecast.json`
- `assets/models/generic/blue.glb`
- `assets/models/generic/gold.glb`
- `assets/models/generic/green.glb`
- `docs/screenshots/analyst.png`
- `docs/screenshots/back.png`
- `docs/screenshots/compare.png`
- `docs/screenshots/directory.png`
- `docs/screenshots/home.png`
- `docs/screenshots/light.png`
- `docs/screenshots/login.png`
- `docs/screenshots/match.png`
- `docs/screenshots/matchup.png`
- `docs/screenshots/model.png`
- `docs/screenshots/onboarding.png`
- `docs/screenshots/player.png`
- `docs/screenshots/players.png`
- `docs/screenshots/predictions.png`
- `docs/screenshots/pressure.png`
- `docs/screenshots/profile.png`
- `docs/screenshots/rankings.png`
- `docs/screenshots/registration.png`
- `docs/screenshots/report.png`
- `docs/screenshots/scouting.png`
- `docs/screenshots/settings.png`
- `docs/screenshots/splash.png`
- `docs/screenshots/teams.png`
- `lib/core/account.dart`
- `lib/core/archive.dart`
- `lib/core/design.dart`
- `lib/core/local.dart`
- `lib/features/charts.dart`
- `lib/features/curator.dart`
- `lib/features/forecast.dart`
- `lib/features/lab.dart`
- `lib/features/mesh.dart`
- `lib/features/scouting.dart`
- `lib/features/showcase.dart`
- `ml/README.md`
- `ml/train_model.py`
- `supabase/functions/analyst/index.ts`
- `supabase/migrations/202612190001_workspace.sql`
- `supabase/migrations/202612190002_curators.sql`
- `test/app_test.dart`
- `test/archive_test.dart`
- `test/preview_test.dart`
- `tools/avatar.py`
- `tools/bundle.py`
- `tools/dataset.py`
- `tools/lines.py`
- `tools/requirements.txt`
- `tools/test_dataset.py`
- `tools/test_pipeline.py`

## Manual review

Use the following from the repository root. Review any changes made after this inventory before staging. These commands intentionally omit the earlier analysis_options.yaml edit.

```powershell
git branch --show-current
git status --short --untracked-files=all
git diff
git add -- .env.example .gitignore pubspec.yaml pubspec.lock README.md AGENTS.md AI_SETUP.md ANALYTICS_FORMULAS.md ARCHITECTURE.md CHANGES.md CONFIGURATION.md DATABASE.md DEVELOPMENT_PLAN.md FINAL_PROJECT_STATUS.md ML_SETUP.md PLAYER_ASSETS.md REQUIREMENTS_TRACEABILITY.md SUPABASE_SETUP.md TESTING.md USER_GUIDE.md VIVA_QUESTIONS.md android assets docs lib ml supabase test tools
git diff --cached --stat
git diff --cached --check
git diff --cached
git commit -m "Build PerformanceIQ Android analytics, offline PSL archive, 3D viewer and forecasts"
git push -u origin rafay-development
```
