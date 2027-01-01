# spotify_sdk_platform_interface

Common platform interface, Pigeon bridge (`PigeonSpotifySdk`), Spotify Connect REST client (`SpotifyConnectApiClient`), mobile lifecycle manager, data models, enums, and Flutter exception mapping shared across the [`spotify_sdk`](https://pub.dev/packages/spotify_sdk) federated plugin suite ([GitHub](https://github.com/brim-borium/spotify_sdk)).

App developers should depend on [`spotify_sdk`](https://pub.dev/packages/spotify_sdk) directly rather than this package. Platform plugin authors extend `SpotifySdkPlatform` and register their implementation via `SpotifySdkPlatform.instance`.

This package re-exports [`spotify_sdk_auth`](https://pub.dev/packages/spotify_sdk_auth) so all federated implementations share the same `SpotifyToken`, `SpotifyTokenStore`, `SpotifyAuthClient`, and `SpotifyException` types, and powers `SpotifyConnectApiClient` through modular [`spotify_sdk_web_api`](https://pub.dev/packages/spotify_sdk_web_api) (`player.dart`) transport with single-flight `401` refresh and `429` backoff.
