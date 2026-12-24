/// The Android platform implementation of `spotify_sdk`.
library;

import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';

/// The Android implementation of [SpotifySdkPlatform].
class SpotifySdkAndroid extends PigeonSpotifySdk {
  /// Creates a [SpotifySdkAndroid] platform implementation instance.
  new({super.api, super.authClient, super.logger, super.random});

  /// Registers this class as the default instance of [SpotifySdkPlatform].
  static void registerWith() {
    SpotifySdkPlatform.instance = SpotifySdkAndroid();
  }
}
