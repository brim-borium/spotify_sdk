# Coding Standards for `spotify_sdk`

Guidelines and standards enforced during code review (via `/code-review`).

---

## 1. Architectural Patterns

### Pigeon-Generated Platform Bridge (Android & iOS)
- **Single Canonical Schema**: Define all native host methods, typed DTOs, enums, and the 5 event streams in `packages/spotify_sdk_platform_interface/pigeons/spotify_sdk_api.dart` using `pigeon` (`@HostApi` + `@asyncCallback` for async methods and `Stream<T>`). Never edit generated `*.g.dart`, `*.g.kt`, or `*.g.swift` files manually; regenerate via `melos run generate:all`.
- **Internal Wire DTOs -> Public Domain Models**: Keep generated `*Dto` types internal (`lib/src/generated/spotify_sdk_api.g.dart`) and map them inside `PigeonSpotifySdk` to the public domain models in `packages/spotify_sdk_platform_interface/lib/models/`.
- **Consolidated API**: Expose public methods and event streams through `packages/spotify_sdk/lib/spotify_sdk.dart`.
- **Synchronized Event Streams**: Support all 5 standard event streams across all platforms (`playerState`, `playerContext`, `connectionStatus`, `capabilities`, `userStatus`).
- **Eager Bridge Registration & Broadcast Semantics**: Register `SpotifyHostApi` eagerly on engine attachment (`onAttachedToEngine` on Android, `register(with:)` on iOS) so pre-connect Dart `.listen()` calls never fail; attach and detach the underlying native remote API on session connect/disconnect, and expose shared ref-counted broadcast streams in `PigeonSpotifySdk`.

---

## 2. Models & Code Generation

- **Placement**: Place platform-channel Dart models in `packages/spotify_sdk_platform_interface/lib/models/` using `json_serializable`. Lightweight pure-Dart value models in `packages/spotify_sdk_auth` (such as `SpotifyToken`) may use `@immutable` hand-written serialization to avoid `build_runner` overhead and stay WASM-lean.
- **Generation**: Auto-generate all `.g.dart` files via `melos run generate:all`. Never edit `.g.dart` files manually.
- **Serialization Keys**: Annotate fields with `@JsonKey(name: 'snake_case')` matching native Spotify SDK payload structure.

---

## 3. Error Handling & Exceptions

- **Defensive Channel Invocations**: Wrap native channel invocations in `try-on Exception` blocks.
- **Specific Exception Types**: Catch `PlatformException` (native errors) and `MissingPluginException` (unimplemented wrappers).
- **Structured Domain Exceptions**: Log errors via `_logException` with the Logger package, mapping to typed `SpotifyException` domain instances (`SpotifyAuthenticationException`, `SpotifyNotInstalledException`, `SpotifyConnectionException`, `SpotifyPlaybackException`, `SpotifyLibraryException`, `SpotifyImageException`, etc.).
- **Preserve Cause**: Always preserve the root `cause` and native error details when propagating domain exceptions.
- **Hierarchy & Re-exports**: Maintain the pure-Dart `SpotifyException` hierarchy in `packages/spotify_sdk_auth`, re-export it alongside `SpotifyPlatformExceptionMapper` in `spotify_sdk_platform_interface`, and expose it from `spotify_sdk`.

---

## 4. Naming & Style Conventions

- **Dart APIs**: Use `camelCase` for methods, parameters, and variables.
- **Pigeon Schema**: Prefix wire DTOs/enums with `*Dto` (never `Pigeon*`) and declare `Stream<T>` methods with `subscribe*` names on `SpotifyHostApi`.

---

## 5. Deprecation Management Policy

Follow the canonical deprecation lifecycle in [.agents/rules/deprecation.md](.agents/rules/deprecation.md) (SemVer sunset window, `@Deprecated(...)` format naming replacement + removal major version, native Kotlin/Swift parity, example-app migration, and Conventional Commit changelog conventions — never edit existing packages' `CHANGELOG.md` manually in PRs).

---

## 6. Platform-Specific Standards

Review against platform-scoped rules when modifying native implementations:
- **Android**: See `.agents/rules/android.md`.
- **iOS**: See `.agents/rules/ios.md`.
- **Web**: See `.agents/rules/web.md`.
- **E2E Testing**: See `.agents/rules/e2e_testing.md`.
