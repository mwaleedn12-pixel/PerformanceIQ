# PerformanceIQ

PerformanceIQ is a dark, cricket-first analytics app built with Flutter and Dart.
The project is being implemented in functional-requirement increments from the
provided December 2026 SRS. Each completed FR is recorded in its own commit.

## Getting started

Install Flutter 3.35+ and Dart 3.9+, then run:

```sh
flutter pub get
flutter run --dart-define=SUPABASE_URL=https://xiytslnscinehqvczxux.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
```

The publishable key is passed to the mobile client at build time. Never put the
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
