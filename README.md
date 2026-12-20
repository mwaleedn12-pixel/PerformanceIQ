# PerformanceIQ

**Beyond the Score.** Search historical international and domestic matches as a guest. The offline archive uses [Cricsheet JSON](https://cricsheet.org/downloads/) and its [register](https://cricsheet.org/register/people.csv). Data © Cricsheet under [ODC-By 1.0](https://opendatacommons.org/licenses/by/1.0/). See [coverage](docs/coverage.json), [APK verification](docs/release-verification.json) and [portrait credits](PLAYER_ASSETS.md). All totals are limited to available matches.

## Refresh the offline archive

Download all_json.zip as build/world.zip and the register as build/people.csv from Cricsheet. Run these commands from the repository root with Python 3.11 or later. Supply all desired ZIPs in the same bundle command. The first occurrence of each match ID wins. Use a clean staging directory for a new snapshot.

```powershell
python tools/bundle.py build/people.csv build/world.zip
flutter build apk --release
python tools/verify_release.py
```

The Flutter asset index contains match metadata, team totals and rankings. Player histories are grouped by Cricsheet ID prefix and read on demand. Each scorecard points to an individually compressed block in assets/cards. The bundle command accepts the complete archive directly. The administrative dataset preview and Supabase import remain separate workflows for smaller batches.

## Start here

Use Flutter stable 3.47.4, Android SDK and a connected Android target. Run the following in the repository and choose Continue as guest. No keys are needed for the local walkthrough.

```powershell
flutter pub get
flutter devices
flutter run
```

The app supports analysis of player form, teams, head-to-head results, innings and phases, searchable history, rankings, a scouting lab, deterministic analyst queries and statistical match summaries. Open a player for available statistics, analysis and the run forecast. Supabase accounts, remote tables and optional AI summaries need separate setup.

- [User guide](USER_GUIDE.md) and [configuration](CONFIGURATION.md)
- [Architecture](ARCHITECTURE.md), [database](DATABASE.md) and [Supabase setup](SUPABASE_SETUP.md)
- [Analytics definitions](ANALYTICS_FORMULAS.md), [training](ML_SETUP.md) and [analyst configuration](AI_SETUP.md)
- [Verification](TESTING.md), [requirements](REQUIREMENTS_TRACEABILITY.md), [status](FINAL_PROJECT_STATUS.md) and [viva](VIVA_QUESTIONS.md)

## Original project notes

The historical notes below preserve the initial implementation and the earlier T20 archive example. They describe the original prototype. For this branch use the instructions above, including both new migrations before importing. Authentication now uses Supabase when configured.

<details><summary>Original README</summary>

# PerformanceIQ

PerformanceIQ is a dark, cricket-first analytics app built with Flutter and Dart.
The project is being implemented in functional-requirement increments from the
provided December 2026 SRS. Each completed FR is recorded in its own commit.

## Getting started

Install Flutter 3.35+ and Dart 3.9+, then run:

```sh
flutter pub get
flutter run
```

The default project includes its publishable key. For a different project, pass both SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY with --dart-define. Never put the
Supabase secret key in Flutter code, a `--dart-define`, or a committed file.

## Load the Cricsheet dataset

1. In the Supabase project's SQL Editor, run
   [`supabase/migrations/202612050001_cricket_data.sql`](supabase/migrations/202612050001_cricket_data.sql).
2. From PowerShell, import a small initial batch from the supplied archive:

   ```powershell
   python .\tools\import_cricsheet.py E:\Downloads\t20s_json.zip --limit 100
   ```

   The importer asks for the Supabase secret key with hidden input. To import all
   5,912 matches after reviewing the sample, run the same command without
   `--limit 100`. The importer is safe to re-run; rows are upserted by source ID.
3. Start the app with the Flutter command above. Once the tables are populated,
   Home shows recent matches and teams, and Explore loads player records from
   Supabase.

The `cricket_players` table contains names, teams, formats, year coverage, and
match counts derived from Cricsheet. Country, player role, and batting/bowling
styles are left empty because this source does not provide those profile fields.
The app only shows filters when their values exist.

## Implemented requirements

- **FR-01 — Account and Authentication:** responsive sign-in, registration, and
  account-recovery screens with form validation and a demo-only local session.
- **FR-02 — User Profile:** profile editing, preferences, favorites, and saved
  analysis examples in the signed-in profile.
- **FR-03 — Home Dashboard:** personalized greeting, quick analytics links,
  recent match placeholders, and popular teams with clear sample-data labels.
- **FR-04 — Player Directory:** searchable sample player list with country,
  role, batting/bowling style, team, format, and period filters.
- **Cricsheet / Supabase data source:** import tooling and read-only client
  queries for players and recent matches. Example entries remain as a fallback
  until the Supabase tables are populated.

The current authentication flow is a UI prototype. It does not connect to an
identity provider or store credentials; production authentication needs a
configured backend or provider.

### Cricket data attribution

Match data: [Cricsheet](https://cricsheet.org/matches/), licensed under the
[Open Data Commons Attribution License](https://opendatacommons.org/licenses/by/1.0/).
The import records this source and license with each match and player row.

</details>
