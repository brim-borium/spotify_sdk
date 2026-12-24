## 5.0.0-dev.1

 - **FIX**(platform_interface): add missing meta dependency for Pigeon generated code.

## 5.0.0-dev.0

> Note: This release has breaking changes.

 - **FEAT**(auth): extract pure-Dart spotify_sdk_auth package with serverless PKCE, token store, and loopback adapter (#327).
 - **BREAKING** **REFACTOR**(bridge): migrate Android and iOS platform channels to Pigeon (#329).

    Migration:
    - Apps using the public `SpotifySdk` API, models, and streams require no code changes.
    - Custom subclasses or tests importing `MethodChannelSpotifySdk`, `PlatformChannelGateway`, or `platform_channels.dart` should target `SpotifySdkPlatform` / `PigeonSpotifySdk` instead.


## 4.5.0

 - Initial workspace extraction of pure-Dart `spotify_sdk_auth` package.
