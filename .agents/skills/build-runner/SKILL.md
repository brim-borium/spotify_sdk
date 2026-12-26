---
name: build-runner
description: Generate Dart JSON models and Pigeon bridge bindings using melos run generate:all.
---

# Code Generation (`build-runner`)

Regenerate `json_serializable` (`*.g.dart`) models in [packages/spotify_sdk_platform_interface/lib/models/](packages/spotify_sdk_platform_interface/lib/models) and Pigeon bindings (`spotify_sdk_api.g.dart`, `SpotifySdkApi.g.kt`, `SpotifySdkApi.g.swift`) together from the repo root.

## Invocation

Run from repo root using the pinned Flutter SDK (`.fvm/flutter_sdk/bin`):
```bash
melos run generate:all
```

This runs `dart run build_runner build` inside `packages/spotify_sdk_platform_interface`, runs `dart run pigeon --input pigeons/spotify_sdk_api.dart`, and formats `lib/src/generated`.

## Rules

- Never edit `*.g.dart`, `*.g.kt`, or `*.g.swift` files manually.
- Ensure model files carry matching `part` directives (e.g. `part 'track.g.dart';`).
- Annotate fields with `@JsonKey(name: 'snake_case')` for Spotify SDK JSON payloads.
