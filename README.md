# Ace Count

A blackjack card counting trainer for Android and iOS, built with Flutter. It teaches counting from the first card, then drills it until it is quick.

It is a practice tool for home. Do not use it at a casino table: see [Legal and responsible play](#legal-and-responsible-play).

## Features

- **Tutorial.** Twelve interactive lessons and one optional: why counting works, blackjack basics, card values, the running count, cancelling pairs, decks left and the true count, basic strategy, bet sizing, deviations, bankroll and risk, table practice, and conduct and the law. Each has exercises with explanations and a short quiz. Your place is saved.
- **Drills.** Card flash, running count, deck countdown, true count, basic strategy and deviations, at several levels, with instant feedback, streaks and saved bests.
- **Practice table.** Blackjack against a dealer with practice chips and a real multi-deck shoe: split, double, surrender and insurance, a count you can show or hide, count checks, and optional coaching on plays and bets.
- **Practice counter.** A manual counter for a deck of cards at home, with undo, deck count and true count.
- **Reference.** Strategy charts that follow your rules, counting systems, deviations and a glossary.
- **Progress and settings.** Statistics, table rules, light and dark themes.

Counting systems: Hi-Lo, KO, Hi-Opt I, Omega II and Zen. The lessons and deviations use Hi-Lo.

Everything works offline and is stored on the device. There are no accounts, ads, analytics or real-money play. The release build asks for no permissions. If the phone's own backup is on, Google or Apple may include the app's data in it.

## Requirements

- Flutter 3.50.4, the version CI uses
- Android: JDK 17 and the Android SDK. The app runs on Android 7.0 (API 24) and later.
- iOS: a Mac with Xcode. The app runs on iOS 15 and later.

## Run

```sh
flutter pub get
flutter run
```

## Check

CI runs these on every pull request:

```sh
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
```

## Build

```sh
flutter build apk --release              # Android, to install directly
flutter build appbundle --release        # Android, for Google Play
flutter build ios --release --no-codesign  # iOS, compile check only
flutter build ipa --release              # iOS, needs signing
```

The app was written on Linux without the Android SDK or Xcode, so only the analyzer and tests ran there. CI makes the native builds: check the latest run under Actions for their state. The app has not been tried on a real device.

### Android signing

Without a release key, builds are signed with the debug key. That is fine for testing, but Google Play does not accept it. To sign with your own key:

1. Create a keystore and keep it, and its passwords, somewhere safe:

   ```sh
   keytool -genkeypair -v -keystore ~/ace-count.jks -alias ace-count -keyalg RSA -keysize 2048 -validity 10000
   ```

2. For local builds, create `android/key.properties`:

   ```properties
   storeFile=/absolute/path/to/ace-count.jks
   storePassword=...
   keyAlias=ace-count
   keyPassword=...
   ```

   Save the file as UTF-8. If a value contains a backslash, write it twice. If it starts with a space, put a backslash before it.

3. For CI, add these repository secrets: `ANDROID_KEYSTORE_BASE64` (the keystore, encoded with `base64`), `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD`, exactly as they are. Only builds of `main` use them. Pull requests and other branches are signed with the debug key.

Never commit a keystore or `key.properties`. Git ignores both.

### iOS signing

Open `ios/Runner.xcworkspace` in Xcode, select the Runner target, and choose your team under Signing & Capabilities. You may need to change the bundle identifier to one you own. An Apple Developer Program membership is needed for TestFlight and the App Store.

The App Store and TestFlight accept only numbers in the version. For a pre-release such as `1.1.0-beta.1+3`, build with `flutter build ipa --release --build-name=1.1.0`.

CI keeps an unsigned iOS build as a workflow artifact. It cannot be installed on a phone until it is signed.

## How releases work (GitOps)

`main` is the single source of truth. Nobody builds or uploads a release by hand.

1. Open a pull request. `ci.yml` checks formatting, runs the analyzer and tests, and builds for Android and iOS.
2. Merge it. `release.yml` runs the same checks on `main`, then compares `version` in `pubspec.yaml` with the published GitHub Releases.
3. If that version has no release, it is tagged and published with an APK and an app bundle. If it has one, nothing happens.

To release, change `version` in `pubspec.yaml`, for example `1.0.1+2` (raise the number after `+` every time). A suffix, such as `1.1.0-beta.1+3`, makes a pre-release. `0.0.0` means "do not release". To roll back, revert the change and release it under a new, higher version. If you delete a release to publish its version again, delete its tag as well.

Until the Android signing secrets exist, releases are signed with a temporary debug key and marked as pre-releases. Adding the secrets does not replace a version that is already out: raise the version to publish a signed one.

## Structure

| Path | Contents |
|---|---|
| `lib/core` | Pure Dart: cards, shoe, counting systems, strategy, round engine, drill problems, lesson model |
| `lib/state` | Settings, progress and statistics, saved with `shared_preferences` |
| `lib/ui` | Theme and shared widgets |
| `lib/features` | One folder per part of the app, including the lesson content |
| `lib/app` | Navigation and startup |
| `test` | Tests, laid out like `lib` |
| `tool/generate_icons.dart` | Draws the app icon and launch images |

Dependencies point one way: `core`, `state`, `ui`, `features`, `app`. Features do not import each other. `test/architecture_test.dart` enforces this.

To change the icon, edit the script and run `dart run tool/generate_icons.dart`.

## Legal and responsible play

Counting cards in your head is legal in the US, though a casino can refuse to serve you. Using a phone or any other device to count at a casino table is a crime in some places, including Nevada (NRS 465.075). Laws differ elsewhere, so check yours. This is general information, not legal advice.

A skilled counter with a good bet spread may gain an edge of roughly 0.5% to 1.5%. Swings are large, and losing over many sessions is normal. Nothing here promises a profit.

If gambling is causing you harm, talk to someone. In the US, call or text 1-800-MY-RESET. Elsewhere, look for your national gambling helpline.

## License

[MIT](LICENSE)
