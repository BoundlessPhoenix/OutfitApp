# OutfitApp

A simple app for pairing clothes from your wardrobe for different scenarios.

## Status

Early development: photograph your clothes, get outfit ideas for an occasion, and save the ones you like.

## Requirements (Windows)

- Flutter 3.50.1 (stable) with Dart 3.14.0.
- Visual Studio 2026 with the "Desktop development with C++" workload.
- Windows Developer Mode turned on.

Check your setup with `flutter doctor`.

## Run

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

## Project layout

```text
lib/                      # the Flutter app
packages/outfit_engine/   # outfit pairing rules (pure Dart)
test/                     # unit and widget tests
integration_test/         # end-to-end app tests
```

## License

GPL-3.0. See [LICENSE](LICENSE).
