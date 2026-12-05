# PerformanceIQ

PerformanceIQ is a dark, cricket-first analytics app built with Flutter and Dart.
The project is being implemented in functional-requirement increments from the
provided December 2026 SRS. Each completed FR is recorded in its own commit.

## Getting started

Install the Flutter SDK, then run:

```sh
flutter pub get
flutter run
```

## Implemented requirements

- **FR-01 — Account and Authentication:** responsive sign-in, registration, and
  account-recovery screens with form validation and a demo-only local session.
- **FR-02 — User Profile:** profile editing, preferences, favorites, and saved
  analysis examples in the signed-in profile.
- **FR-03 — Home Dashboard:** personalized greeting, quick analytics links,
  recent match placeholders, and popular teams with clear sample-data labels.
- **FR-04 — Player Directory:** searchable sample player list with country,
  role, batting/bowling style, team, format, and period filters.

The current authentication flow is a UI prototype. It does not connect to an
identity provider or store credentials; production authentication needs a
configured backend or provider.
