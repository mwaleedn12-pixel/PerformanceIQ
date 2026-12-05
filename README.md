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

The current authentication flow is a UI prototype. It does not connect to an
identity provider or store credentials; production authentication needs a
configured backend or provider.
