# Coding Standards for `spotify_sdk`

Guidelines and standards enforced during code review (via `/code-review`).

---

## 1. Architectural Patterns

### Centralized Bridge Pattern
- **Central Constants**: Store all method channel names and parameter keys in `packages/spotify_sdk_platform_interface/lib/platform_channels.dart`, mirrored natively in `SpotifySdkConstants.kt` (Android) and `SpotifySdkConstants.swift` (iOS).
- **Consolidated API**: Expose public methods and event streams through `packages/spotify_sdk/lib/spotify_sdk.dart`.
- **Synchronized Channels**: Support all 5 standard event channels across all platforms (`player_state`, `player_context`, `connection_status`, `capabilities`, `user_status`).
- **Eager StreamHandler Registration**: Register all 5 `EventChannel` stream handlers eagerly on engine attachment (`onAttachedToEngine` on Android, `register(with:)` on iOS) so pre-connect Dart `.listen()` calls never fail with `MissingPluginException`; attach and detach the underlying native remote API on session connect/disconnect.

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
- **Native Bridges**: Match Dart method casing exactly across Kotlin, Swift, and JavaScript.
- **Event Channels**: Append `_subscription` suffix to all event channel names.
- **Formatting**: Adhere to standard `dart format` across all Dart code.

---

## 5. Deprecation Management Policy

Follow a strict, predictable deprecation lifecycle before removing or breaking any public API across the monorepo:

- **Dart Annotation Format**: Always annotate deprecated public symbols with `@Deprecated('<actionable replacement>. Will be removed in v<MAJOR>.0.0.')`, naming the exact replacement API and target removal major version (e.g., `@Deprecated('Use SpotifySdkAuth.authorize() instead. Will be removed in v6.0.0.')`).
- **SemVer Lifecycle**:
  - Introduce deprecations in a **minor** release (`vX.Y.0`) only once the replacement API is available.
  - Keep deprecated APIs functioning and covered by unit tests through at least one minor/major cycle; remove them only in the announced **major** release (`v(X+1).0.0`) unless an upstream Spotify SDK or Web API removal forces an immediate break.
- **Cross-Platform Parity**: Mirror native deprecations with Kotlin `@Deprecated(message = "...", replaceWith = ReplaceWith("..."))` and Swift `@available(*, deprecated, message: "...")` when deprecating native bridge symbols.
- **Docs, Example & Melos Changelog**:
  - Do **not** edit existing packages' `CHANGELOG.md` manually in PRs; `melos version` auto-generates changelogs from conventional commit titles (for minor deprecations, use `feat(<scope>): deprecate <old> in favor of <new> (removal in v<MAJOR>.0.0)`) and `BREAKING CHANGE:` commit bodies (for major removals, enabled via `changelogCommitBodies`). Brand-new workspace packages introduced in a PR may include a minimal seed `CHANGELOG.md` matching their initial `pubspec.yaml` version for `pana` / pub.dev compliance.
  - Update `packages/spotify_sdk/example/` immediately to use the non-deprecated replacement so the example app stays warning-free under `melos run analyze`.
  - Document upcoming removals in `README.md` migration notes when a downstream Spotify platform change affects users ahead of a major version.

---

## 6. Platform-Specific Standards

Review against platform-scoped rules when modifying native implementations:
- **Android**: See `.agents/rules/android.md`.
- **iOS**: See `.agents/rules/ios.md`.
- **Web**: See `.agents/rules/web.md`.
- **E2E Testing**: See `.agents/rules/e2e_testing.md`.
