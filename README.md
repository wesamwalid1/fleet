# Fleet App

Fleet App is a Flutter client for company drivers to view custody balances, trips, approvals, and related cash workflows—with English and Arabic support.

## Overview

Fleet App gives drivers a clear view of the money they hold and the actions that change it: available, frozen, and total balance; recording expenses against trips; sending cash to other drivers; requesting or returning cash to the vault; and responding to pending approvals. Amounts are shown in EGP. The product is designed for mobile use in the cab, including Light and Dark themes and full right-to-left layout in Arabic.

This repository contains the Flutter application package `driver_portal_app`.

## Current Project Status

Fleet App is a **functional UI demo** backed by **mock business data**.

- There is **no production backend** and **no live financial API**.
- Sign-in uses a **mock authentication** path; a demo session and user preferences (such as language and theme) can be persisted locally.
- Balances, trips, approvals, history, and related ledger behavior are **mock demonstration data** held for the running app session—not a persisted financial ledger.
- The app is **not production-ready** and must not be treated as a live custody system.

## Features

Implemented in the current mock-backed build:

- Mock sign-in with a persisted demo session (cold start can reopen Home)
- Home dashboard: balances, financial visibility controls, limit meter, and active trip
- Record expense (trip-scoped and general flows)
- Send cash, request cash, and withdraw / return cash flows
- Approvals inbox with inline actions and detail sheets
- Transaction history and recent activity on Home
- Profile: language, dark mode, navigation shortcuts, and a locally stored driver photo
- English and Arabic localization (Arabic uses RTL layout)
- Light and Dark themes with Fleet design tokens (`AppPalette`)
- Offline awareness (banner, blocked online actions, unavailable placeholders)
- Notifications center; Android local notifications where the platform supports them

## Technology Stack

| Area | Libraries |
| --- | --- |
| Framework | Flutter, Dart (`sdk: ^3.13.5`) |
| State | `flutter_bloc`, `equatable`, `bloc_concurrency` |
| Localization | `flutter_localizations`, `intl` (gen-l10n) |
| Persistence | `shared_preferences` |
| Connectivity | `connectivity_plus`, `http` (Internet reachability probe only—not a business API) |
| Notifications | `flutter_local_notifications` (Android-oriented) |
| Driver photo | `image_picker`, `file_picker`, `crop_your_image`, `image` |

## Architecture

The codebase follows **Clean Architecture** with a **feature-first** layout:

- **Domain** — entities, repository contracts, use cases
- **Data** — mock data sources and repository implementations
- **Presentation** — pages, widgets, BLoCs/Cubits

Shared infrastructure lives under `lib/core/` (theme, locale, connectivity, routing, session, navigation, shared widgets). After authentication, `HomeScope` wires session repositories and BLoCs; `PortalShell` hosts the main tabs (Home, Approvals, History, Profile) and related navigation. Named routes for login and cash flows are defined in `AppRoute`.

## Project Structure

```text
lib/
  main.dart
  core/           # theme, locale, connectivity, routing, session, shared UI
  features/       # auth, home, finance, approvals, history, profile, …
  l10n/           # ARB sources and generated localizations

test/
  core/
  features/
  support/
```

Platform folders (`android/`, `ios/`, `web/`, …) follow the standard Flutter layout. Product focus for this README is **Android-first**, with **Web** supported for development and demos.

## Localization and RTL / LTR

- Supported locales: **English (`en`)** and **Arabic (`ar`)**
- Arabic uses **RTL**; English uses **LTR**
- Strings are generated via Flutter gen-l10n (`l10n.yaml`, `lib/l10n/`)
- Language can be changed from Profile

## Theming

- Light and Dark visual themes built from Fleet palette tokens (`AppPalette` / `AppColors`)
- Theme preference is persisted (`ThemeRepository`); native splash colors sync with the saved preference on supported Android builds
- Profile exposes a **Dark Mode** switch (Light ↔ Dark), not a three-option Light / Dark / System picker

## Prerequisites

- Flutter SDK compatible with **Dart 3.13.5+** (see `environment.sdk` in `pubspec.yaml`)
- For Android: Android SDK / emulator or device with USB debugging
- For Web: Chrome (or another Flutter-supported browser)

```bash
flutter doctor
```

## Getting Started

```bash
git clone https://github.com/wesamwalid1/fleet.git
cd fleet
flutter pub get
```

## Running the App

**Android** (device or emulator):

```bash
flutter devices
flutter run
# or target a specific device:
flutter run -d <device_id>
```

**Web:**

```bash
flutter run -d chrome
```

Use `flutter run --release` for a release-mode run on a connected target.

## Demo Credentials

These credentials are for the **mock demo only**. They are not production accounts.

```text
Email: driver@test.com
Password: 123456
```

## Testing and Analysis

```bash
flutter analyze
flutter test test/core test/features
```

## Build

```bash
# Android
flutter build apk --debug
flutter build apk --release

# Web (output under build/web)
flutter build web --release
```

## Current Limitations

- No production backend or live financial API
- Mock authentication and mock business data only
- Not intended for real custody operations
- Web is supported for development/demo; product positioning remains Android-first
- Notifications behavior is platform-specific (strongest on Android)

## Documentation

- [Product Overview](PRODUCT.md)
- [Design System](DESIGN.md)
