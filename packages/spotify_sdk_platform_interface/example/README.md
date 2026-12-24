# `spotify_sdk_platform_interface` Example

This package defines the common platform interface, data models, channel
constants, and `SpotifyException` hierarchy shared by `spotify_sdk` and its
federated platform implementations (`spotify_sdk_android`, `spotify_sdk_ios`,
`spotify_sdk_web`).

App developers should depend on [`spotify_sdk`](https://pub.dev/packages/spotify_sdk)
directly. Platform plugin authors implement `SpotifySdkPlatform`:

```dart
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';

class CustomSpotifySdkPlatform extends SpotifySdkPlatform {
  static void registerWith() {
    SpotifySdkPlatform.instance = CustomSpotifySdkPlatform();
  }
}
```
