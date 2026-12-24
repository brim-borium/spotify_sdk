/// The iOS platform implementation of `spotify_sdk`.
library;

import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';

/// The iOS implementation of [SpotifySdkPlatform].
class SpotifySdkIOS extends PigeonSpotifySdk {
  /// Creates a [SpotifySdkIOS] platform implementation instance.
  new({super.api, super.logger});

  /// Registers this class as the default instance of [SpotifySdkPlatform].
  static void registerWith() {
    SpotifySdkPlatform.instance = SpotifySdkIOS();
  }
}
