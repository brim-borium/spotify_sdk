# 3. Structured Domain Exceptions and Error Mapping

- **Status**: Accepted
- **Date**: 2026-08-13

## Context

Prior to this decision, errors from native platform channels were propagated as untyped `PlatformException`s containing platform-specific string error codes (`authenticationTokenError`, `spotifyNotInstalled`, `errorConnecting`, `playError`, etc.). Consuming Flutter applications were forced to inspect raw string codes with fragile string matching to determine failure reasons.

## Decision

1. **Structured Domain Exception Hierarchy**: Provide `SpotifyException` as a pure-Dart domain exception base class in `spotify_sdk_auth`, re-exported via `spotify_sdk_platform_interface` and `package:spotify_sdk/spotify_sdk.dart` so pure-Dart packages (`spotify_sdk_auth`, `spotify_sdk_web_api`) and Flutter plugins share identical exception types.
2. **Specialized Domain Subtypes**: Provide specific exception subclasses representing domain failure categories:
   - `SpotifyAuthenticationException`
   - `SpotifyUserCancelledException`
   - `SpotifyNotInstalledException`
   - `SpotifyPremiumRequiredException`
   - `SpotifyRateLimitException` (with optional `Duration? retryAfter`)
   - `SpotifyQuotaExceededException` (with optional `Duration? retryAfter`)
   - `SpotifyConnectionException`
   - `SpotifyPlaybackException`
   - `SpotifyLibraryException`
   - `SpotifyImageException`
   - `SpotifyUnimplementedException`
   - `SpotifyGeneralException`
3. **Smart Mapping Factories**:
   - Implement pure-Dart `SpotifyException.fromErrorCode` (including Pigeon's `'channel-error'` -> `SpotifyUnimplementedException`) and Flutter `SpotifyPlatformExceptionMapper.fromPlatformException` / `fromException` in `PigeonSpotifySdk` so Android and iOS never leak raw `PlatformException`s or `MissingPluginException`s.
   - Implement pure-Dart `SpotifyException.fromHttpResponse` to translate Spotify Web API / OAuth HTTP `>= 400` responses (including HTTP `429` with `Retry-After` and `"reason": "QUOTA_EXCEEDED"`, HTTP `403` with `PREMIUM_REQUIRED` or allowlist/scope errors, and HTTP `401`) into typed `SpotifyException` subclasses across `spotify_sdk_auth`, `spotify_sdk_web`, and future REST packages.

## Consequences

- **Type-Safe Error Handling**: Applications can write idiomatic `on SpotifyNotInstalledException catch (e)`, `on SpotifyUserCancelledException catch (e)`, `on SpotifyRateLimitException catch (e)`, `on SpotifyQuotaExceededException catch (e)`, or `on SpotifyPremiumRequiredException catch (e)` blocks uniformly across Android, iOS, and Web.
- **Diagnostics**: Retains full stack traces and original native `PlatformException` or HTTP error payloads in the `cause` and `details` fields.
- **Zero Raw Platform Leaks**: Both `PigeonSpotifySdk` (mobile) and `SpotifySdkPlugin` (web) translate all errors to `SpotifyException` before propagating to callers.
