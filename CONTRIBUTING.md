# Contributing to `spotify_sdk`

Thank you for contributing to `spotify_sdk`.

## Proposing a change

- For public API changes, open a GitHub issue first so we can align on the design before you invest time implementing it.
- For bug fixes, opening an issue or a direct pull request is welcome.

## Before opening a pull request

1. Fork the repository and branch off `main` using a descriptive branch name (for example `feat/...`, `fix/...`, `docs/...`, `chore/...`).
2. Use the Flutter SDK version pinned in [.fvmrc](.fvmrc) (via `fvm` or `.fvm/flutter_sdk/bin`) so local checks match CI.
3. Bootstrap the workspace:
   ```sh
   melos bootstrap
   ```
4. Use a [Conventional Commit](https://www.conventionalcommits.org/) PR title (`feat(scope): ...`, `fix(scope): ...`, `docs(scope): ...`, `refactor(scope)!: ...`). Pull requests are squash-merged, and `melos version` generates `CHANGELOG.md` entries directly from those commit messages. Do **not** edit existing packages' `CHANGELOG.md` files manually.
5. Add or update unit tests for every bug fix or new feature.
6. If you changed models or `pigeons/spotify_sdk_api.dart`, regenerate code:
   ```sh
   melos run generate:all
   ```
7. If you edited the root [README.md](README.md), sync it into `packages/spotify_sdk/README.md`:
   ```sh
   melos run sync:readme
   ```
8. Run local verification gates:
   ```sh
   melos run format
   melos run analyze
   melos run test:all
   melos run test:ios   # macOS only
   ```
   > **Note:** `melos run pana` runs automatically in CI on pull requests and releases — you do not need to run it locally during normal development (use `melos run pana --scope=<package>` if you need to debug a specific package's score locally).
9. Open the pull request and confirm all CI checks pass.

## License

By contributing to `spotify_sdk`, you agree that your contributions will be licensed under the [Apache License 2.0](LICENSE).
