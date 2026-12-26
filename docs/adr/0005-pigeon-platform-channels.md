# 5. Pigeon-Generated Platform Channels (Android & iOS)

- **Status**: Accepted
- **Date**: 2026-12-24

## Context

Previously, `spotify_sdk` hand-maintained method names, event channel names, parameter keys, and JSON serialization across Dart (`platform_channels.dart`, `MethodChannelSpotifySdk`, `PlatformChannelGateway`), Android (`SpotifySdkConstants.kt`, Gson serialization), and iOS (`SpotifySdkConstants.swift`, manual `[String: Any]` dictionaries and unescaped JSON error strings).

This manual bridge caused silent cross-platform drift bugs (including Android `getImage` dimension mismatches, iOS `UserStatus` JSON key drift, force-indexed `PlayerContext` URI parsing, and unescaped error strings in `ConnectionStatusHandler`) and slowed down every new native feature.

## Decision

1. **Single Canonical Pigeon Schema**: Maintain the shared native bridge schema in `packages/spotify_sdk_platform_interface/pigeons/spotify_sdk_api.dart` using `pigeon: ^31.1.0` (`.pubignore`'d so published packages stay clean for `pana`), generating:
   - Dart: `packages/spotify_sdk_platform_interface/lib/src/generated/spotify_sdk_api.g.dart`
   - Kotlin: `packages/spotify_sdk_android/android/src/main/kotlin/de/minimalme/spotify_sdk/SpotifySdkApi.g.kt`
   - Swift: `packages/spotify_sdk_ios/ios/spotify_sdk_ios/Classes/SpotifySdkApi.g.swift`
2. **Unified `@HostApi` with `@asyncCallback` Methods & `Stream<T>`**:
   - Declare all native host methods and all 5 event streams (`subscribePlayerContext`, `subscribePlayerState`, `subscribeConnectionStatus`, `subscribeCapabilities`, `subscribeUserStatus`) directly on `SpotifyHostApi` (following Pigeon `31.0.0`'s removal of `@EventChannelApi`).
   - Annotate async methods and `Stream<T>` methods with `@asyncCallback` so Android (`(Result<T>) -> Unit` + `SpotifySdkApiPigeonEventSink<T>` + `AutoCloseable`) and iOS (`(Result<T, Error>) -> Void` + `SpotifySdkApiPigeonEventSink<T>` + `(() -> Void)`) bridge directly to Spotify's callback-based SDKs without extra coroutine runtimes, while registering all methods and streams eagerly via one `setUp(...)` call on engine attachment.
3. **Internal Wire DTOs Mapped to Public Domain Models**:
   - Keep the public Dart models (`PlayerState`, `Track`, `ConnectionStatus`, `UserStatus`, `ContentItem`, etc.) and public enums in `spotify_sdk_platform_interface` decoupled from Pigeon wire types for full Dart/Web compatibility.
   - Generate internal `*Dto` wire types and map them cleanly inside `PigeonSpotifySdk` (which replaces `MethodChannelSpotifySdk` and `PlatformChannelGateway` as the default `SpotifySdkPlatform` implementation, extended by `SpotifySdkAndroid` and `SpotifySdkIOS` with `dartPluginClass` registration).
   - Wrap each single-subscription Pigeon `Stream<T>` in a shared ref-counted broadcast stream in `PigeonSpotifySdk` so multiple Dart listeners share one native sink and trigger native cleanup when the last listener cancels.
4. **Error Mapping Parity**:
   - Android uses Pigeon `FlutterError(code, message, details)` and iOS uses `PigeonError(code: ..., message: ..., details: ...)` — both arrive in Dart as `PlatformException` and pass through `SpotifyPlatformExceptionMapper`.
   - `SpotifyException.fromErrorCode` maps Pigeon's `'channel-error'` to `SpotifyUnimplementedException` (preserving `MissingPluginException` parity).
5. **CI Freshness Enforcement**:
   - `melos run generate:all` runs both `build_runner` and `dart run pigeon --input pigeons/spotify_sdk_api.dart` followed by `dart format lib/src/generated`, enforced on every PR via `melos run generate:all && git diff --exit-code`.

## Consequences

- **Compile-Time Cross-Platform Safety**: Dart, Kotlin, and Swift share one typed wire contract; channel-name typos, parameter-key mismatches, and JSON-key drift become compile errors.
- **Zero Manual Channel Glue**: Eliminated `platform_channels.dart`, `MethodChannelSpotifySdk`, `PlatformChannelGateway`, `SpotifySdkConstants.kt`, `SpotifySdkConstants.swift`, and `spotify_sdk_web`'s legacy `handleMethodCall` switch.
- **Faster Feature Delivery**: Mobile PKCE (`#308`), native ContentApi (`#310`), and lifecycle resilience (`#311`) all built on this single Pigeon schema, regenerating Dart, Kotlin, and Swift bindings automatically.
