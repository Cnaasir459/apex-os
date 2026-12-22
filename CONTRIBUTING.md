# Contributing

## Branches and pull requests

Create a focused branch from `main`, make one coherent change, and open a pull request describing the motivation, user-visible effects, and validation performed. Keep the root Cargo files, `src/`, `tests/`, `ios/`, `vendor/wgpu-core/`, and `tools/` in their documented locations unless all dependent scripts and workflows are updated together.

APEX OS is built from source. Do not add prebuilt third-party application bundles, compiled third-party resources, game data (`game.wasm`, `.cwasm`, game archives), or torrent files to commits or artifacts. Never use `git add -A` for repository-wide cleanups; stage explicit paths.

## Build and test

For Rust changes, run:

```sh
cargo fmt --all -- --check
cargo test --locked
```

iOS and macOS builds require macOS and the tools documented in [the build guide](docs/build-and-installation.md). Validate changes to IPA packaging or its workflow on macOS or through GitHub Actions, and keep artifact paths and names compatible unless the change intentionally updates their consumers and documentation. Do not claim an iOS build or gameplay passed without actual macOS/Xcode or device evidence.

## Licensing and attribution

This repository contains GPL-3.0-licensed code from [Muguet](https://github.com/c22dev/muguet). Preserve every `LICENSE` file, upstream attribution notice, and any third-party license included with the app bundle or vendored code. Do not remove or rewrite notices as part of unrelated cleanup.
