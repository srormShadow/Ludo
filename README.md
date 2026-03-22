# Ludo Royale

Ludo Royale is a Flutter-based Ludo game with a polished mobile-first interface, bot opponents, and Firebase-backed online room support.

## Features

- Local matches against three AI-controlled opponents
- Online room creation and room-code joining
- Animated splash, lobby, waiting room, and game views
- Coin-powered superpowers for controlling dice outcomes
- Cross-platform Flutter scaffolding for Android, iOS, web, desktop, and tests

## Tech Stack

- Flutter
- Dart
- Firebase Core
- Firebase Authentication
- Cloud Firestore

## Project Structure

```text
lib/
  core/       Game rules, AI, local engine, Firestore engine, and shared types
  screens/    Splash, lobby, local game, and online game flows
  widgets/    Board, dice, superpower HUD, and pawn rendering
```

## Getting Started

### Prerequisites

- Flutter SDK
- Dart SDK
- Firebase project setup if you want online multiplayer enabled

### Run locally

```bash
flutter pub get
flutter run
```

### Useful commands

```bash
flutter analyze
flutter test
flutter build apk
```

## Firebase

This repo includes `lib/firebase_options.dart` and platform Firebase configuration for the current project setup. If you want to point the game at a different Firebase project, regenerate those files with FlutterFire and replace the platform config files.

## Notes

- Local mode is fully self-contained.
- Online mode depends on Firebase initialization succeeding at startup.
- Generated build artifacts such as APK files are intentionally ignored from version control.
