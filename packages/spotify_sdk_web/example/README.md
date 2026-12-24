# `spotify_sdk_web` Example

This package is the endorsed Web implementation of
[`spotify_sdk`](https://pub.dev/packages/spotify_sdk). Add `spotify_sdk` to
your app's `pubspec.yaml` rather than depending on `spotify_sdk_web` directly:

```dart
import 'package:spotify_sdk/spotify_sdk.dart';

Future<void> connectOnWeb() async {
  await SpotifySdk.connectToSpotifyRemote(
    clientId: 'YOUR_CLIENT_ID',
    redirectUrl: 'http://127.0.0.1:8080/callback.html',
  );
}
```

For a complete runnable Flutter application demonstrating Web Playback SDK
setup, PKCE authentication, playback controls, and library management, see the
[`spotify_sdk` example app](https://github.com/brim-borium/spotify_sdk/tree/main/packages/spotify_sdk/example).
