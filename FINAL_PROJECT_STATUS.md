# PerformanceIQ handoff

**Working milestone** on rafay-development, based on b243f97. The player profile 3D viewer has been removed; portraits, analytics and predictions remain. No production data change, deployment or APK was made.

The guest walkthrough uses a bundled, attributed PSL snapshot covering 357 matches and 460 players. It supports scores, pressure rules, player and team comparisons, search, rankings, report generation, a scouting lab and on-device predictions. The historical forecast MAE is 16.26 runs versus a baseline MAE of 17.17. See ML_SETUP.md. A single authorized portrait is bundled. Other players use registry assets or initials.

Flutter analysis is clean after the 3D removal and FR-23/FR-24 updates. Tests were not rerun for those changes. The remaining 21 preview files are Flutter test-engine renders. No live Supabase or external AI validation was performed. Apply the two 20261220 ranking/model migrations before testing remote leaderboards. Native sharing, printing and authentication callbacks must be tested on Android. The app is unsuitable for a production release until those checks and release signing are complete.

REQUIREMENTS_TRACEABILITY.md records the attached SRS's 44 functional requirements with conservative status labels. 1 completed and tested for the defined model scope, 32 partially implemented, 10 implemented but unverified, 1 blocked by external configuration. These are requirement counts, not a completion percentage.

## Review order

1. Open docs/screenshots/home.png, player.png, match.png, predictions.png and analyst.png. Read USER_GUIDE.md.
2. Follow CONFIGURATION.md and TESTING.md. Validate the two new SQL migrations in staging using SUPABASE_SETUP.md. Do not use a secret client key.
3. Review the Git inventory in CHANGES.md before staging. The original analyzer change should be reviewed separately.
4. Address the remaining work in DEVELOPMENT_PLAN.md before submission. Use VIVA_QUESTIONS.md to prepare.
