# Repository Guidelines

## Git & Release Workflow

- Always commit and push changes directly to the `main` branch (`origin/main`) in this repository instead of leaving changes on a separate feature branch or waiting for approval to merge/push.
- Run `flutter analyze` and `flutter test` before pushing when code changes are made.
- For every update to the Android app, bump the version in `pubspec.yaml` (and the displayed version in `lib/src/view/settings/settings_screen.dart`), create a matching git tag (`vX.Y.Z`), and push the tag to `origin` so `.github/workflows/release.yml` builds and publishes a new GitHub Release with the APK.

## Collaboration Preference

- Keep clarifying questions minimal and proceed autonomously with sensible defaults when implementing requested changes.
