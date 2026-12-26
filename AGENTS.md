# Agent Guidelines for `spotify_sdk`

Multi-platform Flutter plugin bridging native Spotify SDKs (Android, iOS, Web) and serverless PKCE auth.

---

## 1. Navigation Pointers

- **Code Review**: Load [CODING_STANDARDS.md](CODING_STANDARDS.md) during `/code-review` (Pigeon bridge patterns, codegen freshness, model generation, error handling, naming, deprecation management).
- **Pigeon Bridge Schema**: [spotify_sdk_api.dart](packages/spotify_sdk_platform_interface/pigeons/spotify_sdk_api.dart)
- **Public API**: [spotify_sdk.dart](packages/spotify_sdk/lib/spotify_sdk.dart)
- **Pure-Dart PKCE Auth & Exceptions**: [packages/spotify_sdk_auth/](packages/spotify_sdk_auth)
- **Mobile Lifecycle & Reconnect Manager**: [app_remote_lifecycle_manager.dart](packages/spotify_sdk_platform_interface/lib/src/app_remote_lifecycle_manager.dart)

---

## 2. Scoped Rules

Consult scoped rule files when touching matching areas:
* **Android**: See [.agents/rules/android.md](.agents/rules/android.md)
* **iOS**: See [.agents/rules/ios.md](.agents/rules/ios.md)
* **Web**: See [.agents/rules/web.md](.agents/rules/web.md)
* **E2E Testing**: See [.agents/rules/e2e_testing.md](.agents/rules/e2e_testing.md)
* **Deprecation Policy (repo-wide)**: See [.agents/rules/deprecation.md](.agents/rules/deprecation.md)

---

## 3. Verification Workflow

Use the Flutter SDK pinned in [.fvmrc](.fvmrc) (via `.fvm/flutter_sdk/bin` or `fvm`) so local checks match CI.

1. **Static Analysis**: `melos run analyze`
2. **Formatting**: `melos run format`
3. **Tests**: `melos run test:all` (plus `melos run test:ios` on macOS)
4. **Code Generation**: `melos run generate:all`
5. **README Sync**: `melos run sync:readme`
6. **Pub Score Verification (CI / release only)**: `melos run pana` — skip during local development; CI runs it automatically on PRs and releases (run locally with `--scope=<pkg>` only when diagnosing a `pana` failure or preparing a release)
7. **Manual Verification**: Run companion demo app in [example/](packages/spotify_sdk/example)

---

## Agent Skills

### Issue Tracker
GitHub issues house tasks and specs for this repository. See [docs/agents/issue-tracker.md](docs/agents/issue-tracker.md).

### Triage Labels
Canonical five-role triage vocabulary. See [docs/agents/triage-labels.md](docs/agents/triage-labels.md).

### Domain Docs
Single-context layout with [GLOSSARY.md](GLOSSARY.md) and [docs/adr/](docs/adr/) at repo root. See [docs/agents/domain.md](docs/agents/domain.md).
