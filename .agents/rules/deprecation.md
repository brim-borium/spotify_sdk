# Deprecation Management Rules for `spotify_sdk`

Apply this lifecycle whenever deprecating, replacing, or retiring any public API, model field, exception, method channel constant, or configuration option across the `spotify_sdk` monorepo.

---

## 1. SemVer Sunset Policy

- **Announce in a Minor Release (`vX.Y.0`)**: Only deprecate a public symbol once its replacement exists and is documented, or when an upstream Spotify SDK/Web API deprecation requires advance warning.
- **Retention Window**: Keep deprecated symbols working and covered by unit tests for at least one minor/major cycle before removal.
- **Remove Only in a Major Release (`v(X+1).0.0`)**: Never remove a deprecated public API in a patch or minor release unless forced by an immediate upstream Spotify platform removal (in which case document the forced break prominently in `CHANGELOG.md`).

---

## 2. Standard Annotations

### Dart (`spotify_sdk`, `spotify_sdk_platform_interface`, federated packages)
Always use the exact `@Deprecated(...)` format naming both the replacement and target removal major version:

```dart
@Deprecated(
  'Use SpotifySdkAuth.authorize() instead. Will be removed in v6.0.0.',
)
```

### Android (Kotlin)
Mirror native bridge deprecations with `@Deprecated` and `ReplaceWith` when applicable:

```kotlin
@Deprecated(
    message = "Use PKCE AuthorizationResponse.Type.CODE instead. Will be removed in v6.0.0.",
    replaceWith = ReplaceWith("getSwapToken(clientId, redirectUrl, scope, result)")
)
```

### iOS (Swift)
Mirror native bridge deprecations with `@available`:

```swift
@available(*, deprecated, message: "Use SPTSessionManager PKCE flow instead. Will be removed in v6.0.0.")
```

---

## 3. Required Accompanying Updates

Every PR introducing a deprecation MUST include:

1. **Docstring Note**: Add a deprecation note and replacement link in the symbol's dartdoc comment so pub.dev API docs surface it clearly.
2. **Melos-Generated Changelog via Conventional Commits**: Do **not** edit `CHANGELOG.md` manually in PRs — `melos version` auto-generates `CHANGELOG.md` from squash-merged PR titles and commit bodies (`melos.command.version.changelogCommitBodies` in root `pubspec.yaml`).
   - **Deprecating in a minor release**: Use a conventional PR title that states the deprecation, replacement, and target removal version, e.g. `feat(auth): deprecate getAccessToken implicit flow in favor of PKCE (removal in v6.0.0)` — Melos automatically records this line in each affected package's `CHANGELOG.md`.
   - **Removing in a major release**: Use a breaking conventional commit (`feat(<scope>)!: remove deprecated <symbol>`) with a `BREAKING CHANGE:` body containing the before/after migration steps; Melos automatically embeds the commit body into `CHANGELOG.md`.
3. **Example App Migration**: Update `packages/spotify_sdk/example/` immediately to use the replacement API so `melos run analyze` stays warning-free.
4. **Tests**: Keep existing unit tests passing for the deprecated API (using `// ignore: deprecated_member_use` scoped to the legacy test) until the symbol is removed, and add tests for the replacement API.
5. **Tracking Issue**: Reference or file a follow-up removal issue tagged for the target major milestone (`v(X+1).0.0`) so deprecated code does not linger indefinitely.
