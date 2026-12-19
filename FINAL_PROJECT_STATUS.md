# PerformanceIQ handoff

**Working milestone** on rafay-development, based on 02cae71. No commit, remote push, production data change, deployment or APK. The existing analysis_options.yaml edit was preserved. The previously untracked lockfile now includes resolved dependencies.

The guest walkthrough uses a bundled, attributed PSL snapshot covering 357 matches and 460 players. It supports scores, pressure rules, player and team comparisons, search, rankings, report generation, representative GLBs, a scouting lab and on-device predictions. The historical forecast MAE is 16.26 runs versus a baseline MAE of 17.17. See ML_SETUP.md. A single authorized portrait is bundled. Other players use registry assets or initials.

Flutter analysis is clean. 12 Flutter and 5 Python tests passed. The 23 preview files are Flutter test-engine renders. No Android SDK or emulator was detected. No live Supabase or external AI validation was performed. Native sharing, printing and authentication callbacks must be tested on Android. The app is unsuitable for a production release until those checks and release signing are complete.

REQUIREMENTS_TRACEABILITY.md records all 44 requirements with conservative status labels. 1 completed and tested for the defined model scope, 34 partially implemented, 8 implemented but unverified, 1 blocked by external configuration. These are requirement counts, not a completion percentage. The full SRS was absent.

## Review order

1. Open docs/screenshots/home.png, player.png, model.png, back.png, match.png, predictions.png and analyst.png. Read USER_GUIDE.md.
2. Follow CONFIGURATION.md and TESTING.md. Validate the two new SQL migrations in staging using SUPABASE_SETUP.md. Do not use a secret client key.
3. Review the Git inventory in CHANGES.md before staging. The original analyzer change should be reviewed separately.
4. Address the remaining work in DEVELOPMENT_PLAN.md before submission. Use VIVA_QUESTIONS.md to prepare.
