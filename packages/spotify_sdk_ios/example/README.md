# `spotify_sdk_ios` Example

This package is the endorsed iOS implementation of
[`spotify_sdk`](https://pub.dev/packages/spotify_sdk). Add `spotify_sdk` to
your app's `pubspec.yaml` rather than depending on `spotify_sdk_ios` directly:

```dart
import 'package:spotify_sdk/spotify_sdk.dart';

Future<void> connectOnIos() async {
  await SpotifySdk.connectToSpotifyRemote(
    clientId: 'YOUR_CLIENT_ID',
    redirectUrl: 'spotify-sdk://auth',
  );
}
```

For a complete runnable Flutter application demonstrating iOS setup, silent
`ASWebAuthenticationSession` PKCE (`authorize`), `SPTSessionManager` token swap,
`ReconnectPolicy`, playback controls, native `ContentApi`, and podcast playback
speed, see the [`spotify_sdk` example app](https://github.com/brim-borium/spotify_sdk/tree/main/packages/spotify_sdk/example).
