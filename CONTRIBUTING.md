# Contributing

## Branches and pull requests

Create a focused branch from `main`, make one coherent change, and open a pull request describing the motivation, user-visible effects, and validation performed. Keep the root Cargo files, `src/`, `tests/`, `vendor/wgpu-core/`, and `PlayGTA5Native.app/` in their documented locations unless all dependent scripts and workflows are updated together.

## Build and test

For Rust changes, run:

```sh
cargo fmt --all -- --check
cargo test --locked
```

iOS and macOS builds require macOS and the tools documented in [the build guide](docs/build-and-installation.md). Validate changes to IPA packaging or its workflow on macOS, and keep artifact paths and names compatible unless the change intentionally updates their consumers and documentation.

## Licensing and attribution

This repository contains GPL-3.0-licensed code from [Muguet](https://github.com/c22dev/muguet). Preserve every `LICENSE` file, upstream attribution notice, and any third-party license included with the app bundle or vendored code. Do not remove or rewrite notices as part of unrelated cleanup.
