# `spotify_sdk_android` Example

This package is the endorsed Android implementation of
[`spotify_sdk`](https://pub.dev/packages/spotify_sdk). Add `spotify_sdk` to
your app's `pubspec.yaml` rather than depending on `spotify_sdk_android`
directly:

```dart
import 'package:spotify_sdk/spotify_sdk.dart';

Future<void> connectOnAndroid() async {
  await SpotifySdk.connectToSpotifyRemote(
    clientId: 'YOUR_CLIENT_ID',
    redirectUrl: 'spotify-sdk://auth',
  );
}
```

For a complete runnable Flutter application demonstrating Android setup,
authentication, playback controls, and event streams, see the
[`spotify_sdk` example app](https://github.com/brim-borium/spotify_sdk/tree/main/packages/spotify_sdk/example).
