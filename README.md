# Ace Count

A blackjack card counting trainer for Android and iOS, built with Flutter. It is a practice tool, not for use at a casino table.

**Status:** in development. This repository currently holds the project setup; the app is on its way.

## Develop

```sh
flutter pub get
flutter test
flutter run
```

## How releases work (GitOps)

`main` is the single source of truth. Nobody builds or uploads a release by hand.

1. Open a pull request. `ci.yml` checks formatting, runs the analyzer and tests, and builds for Android and iOS.
2. Merge it. `release.yml` runs the same checks on `main`, then compares `version` in `pubspec.yaml` with the published GitHub Releases.
3. If that version has no release, it is tagged and published with an APK and an app bundle. If it has one, nothing happens.

To release, change `version` in `pubspec.yaml`, for example `1.0.1+2` (raise the number after `+` every time). `0.0.0` means "do not release". To roll back, revert the change and release it under a new, higher version.

### Android signing

Until these repository secrets exist, builds use a temporary debug key and releases are marked as pre-releases:

`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`

Never commit a keystore or `android/key.properties`; both are ignored by Git.

### iOS

CI checks that the iOS app compiles and keeps an unsigned build as a workflow artifact. It cannot be installed on a phone until it is signed with an Apple Developer account.
