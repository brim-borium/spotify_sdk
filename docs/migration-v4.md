# Migration guide: v3.x to v4.0.0

Historical reference for apps upgrading from `spotify_sdk` `v3.x` to `v4.x` (if you are jumping straight to `v5.0.0`, complete these steps alongside [migration-v5.md](migration-v5.md)).

## 1. Android zero-configuration App Remote AAR

In `v4.0.0`, `spotify_sdk_android` began downloading and wiring the `spotify-app-remote` AAR automatically during Gradle builds.

- Remove any `dart run spotify_sdk:android_setup` calls from scripts or CI.
- Remove `include ':spotify-app-remote'` from `android/settings.gradle` / `android/settings.gradle.kts`.
- Delete any locally vendored `android/spotify-app-remote/` directory.

## 2. Remove locally vendored `spotify-auth` AAR

`com.spotify.android:auth` moved to Maven Central (`5.0.0`):

- Remove `':spotify-auth'` from `android/settings.gradle`.
- Delete `android/spotify-auth/` (including `build.gradle` and `spotify-auth-release-*.aar`).

## 3. Android Auth SDK 5.0.0 (`RedirectUriReceiverActivity`)

Legacy `manifestPlaceholders` (`redirectSchemeName`, `redirectHostName`, `redirectPathPattern`) in `app/build.gradle` were replaced by an explicit `<activity>` declaration inside `<application>` in `android/app/src/main/AndroidManifest.xml`:

```xml
<activity
    android:name="com.spotify.sdk.android.auth.browser.RedirectUriReceiverActivity"
    android:exported="true">
    <intent-filter>
        <action android:name="android.intent.action.VIEW" />
        <category android:name="android.intent.category.DEFAULT" />
        <category android:name="android.intent.category.BROWSABLE" />
        <data
            android:scheme="your-redirect-scheme"
            android:host="your-redirect-host" />
    </intent-filter>
</activity>
```

## 4. Typed domain exceptions (`SpotifyException`)

Untyped `PlatformException` string-code checks were replaced by the structured `SpotifyException` hierarchy (`SpotifyAuthenticationException`, `SpotifyNotInstalledException`, `SpotifyConnectionException`, `SpotifyPlaybackException`, `SpotifyLibraryException`, `SpotifyImageException`, `SpotifyUnimplementedException`, `SpotifyRateLimitException`, `SpotifyQuotaExceededException`, `SpotifyPremiumRequiredException`, `SpotifyUserCancelledException`, `SpotifyGeneralException`).

Before (v3.x):

```dart
try {
  await SpotifySdk.connectToSpotifyRemote(...);
} on PlatformException catch (e) {
  if (e.code == 'spotifyNotInstalled') { /* ... */ }
}
```

After (v4.x+):

```dart
try {
  await SpotifySdk.connectToSpotifyRemote(...);
} on SpotifyNotInstalledException {
  // Prompt user to install Spotify
} on SpotifyException catch (e) {
  // Handle typed Spotify error (e.code, e.message, e.cause)
}
```

## 5. Web migration to `package:web` (WASM)

`spotify_sdk_web` migrated from `dart:html` to `package:web` and `dart:js_interop` for Flutter WebAssembly (`--wasm`) compatibility with no consumer Dart API changes.
