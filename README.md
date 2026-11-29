# OutfitApp

OutfitApp is an iPhone app for photographing your clothes, building a tagged digital wardrobe, and getting outfit ideas for a theme ("90s grunge", "quiet luxury") or a situation ("job interview", "beach wedding", "rainy commute"). Everything stays on your phone: there is no account, no cloud, no network access, and no AI. Outfit suggestions come from a deterministic rules engine, so the same wardrobe and the same request always give the same outfits in the same order.

## Status

Early development. The app shell is in place (one placeholder screen); no features yet.

## Requirements

- **Flutter 3.50.1** (stable channel) with **Dart 3.14.0**. Check with `flutter --version`.
- **Windows desktop development:** Visual Studio 2026 with the "Desktop development with C++" workload, and Windows Developer Mode turned on (plugins need symlinks). Check with `flutter doctor`.
- **iPhone builds:** a Mac with Xcode. See [docs/mac-testing.md](docs/mac-testing.md).

## Run on Windows

Day-to-day development runs as a Windows desktop app with hot reload. The window opens at roughly iPhone size.

```powershell
flutter pub get
flutter run -d windows
```

## Checks

Run these from the repository root before opening a pull request:

```powershell
flutter pub get
flutter analyze
flutter test
Push-Location packages/outfit_engine; dart analyze --fatal-infos; dart test; Pop-Location
flutter test integration_test -d windows
dart format --output=none --set-exit-if-changed lib test integration_test packages/outfit_engine
```

On macOS or Linux, run the engine checks with `(cd packages/outfit_engine && dart analyze --fatal-infos && dart test)`.

## Run on an iPhone

iPhone builds are made on a Mac with Xcode and a free Apple ID. The step-by-step guide is in [docs/mac-testing.md](docs/mac-testing.md).

## Project layout

```text
OutfitApp/
├── lib/                     # the Flutter app
│   ├── app/                 # app widget, router, theme
│   ├── features/            # screens, widgets, and state, one folder per feature
│   ├── data/                # local storage
│   ├── domain/              # app models
│   └── platform/            # small adapters for iOS/Windows differences
├── packages/
│   └── outfit_engine/       # pure Dart, deterministic outfit engine (no Flutter)
├── test/                    # app unit and widget tests
├── integration_test/        # on-device tests (run on the iPhone)
├── ios/                     # iPhone project (built on a Mac)
├── windows/                 # Windows desktop runner (development only)
└── docs/
    └── mac-testing.md       # Mac and iPhone build and test guide
```

The project is a Dart pub workspace: one `flutter pub get` at the root resolves both the app and `packages/outfit_engine`.

## License

GPL-3.0. See [LICENSE](LICENSE).
