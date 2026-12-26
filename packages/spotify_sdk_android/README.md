# spotify_sdk_android

Endorsed Android implementation of [`spotify_sdk`](https://pub.dev/packages/spotify_sdk) ([GitHub](https://github.com/brim-borium/spotify_sdk)).

## Usage

This package is endorsed, so Flutter apps only need to add `spotify_sdk` to `pubspec.yaml`. You do not need to depend on `spotify_sdk_android` directly.

## Platform details

- **Minimum SDK:** Android `minSdk 21` (Java/Kotlin 17).
- **Spotify SDKs:** Resolves `com.spotify.android:auth:5.0.0` via Maven Central and downloads `spotify-app-remote` (`0.8.0`) automatically during Gradle builds.
- **Required manifest setup:** Declare `com.spotify.sdk.android.auth.browser.RedirectUriReceiverActivity` in `AndroidManifest.xml` (required at runtime by `android-auth:5.0.0`). See the [Android setup instructions](https://github.com/brim-borium/spotify_sdk#platform-setup) for full XML examples.
