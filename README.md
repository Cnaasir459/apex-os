# Apex OS

[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-blue.svg)](LICENSE)

A native ARM64 launcher for compatible game files on iOS, iPadOS, and macOS. The iOS app displays as **GTAV RP**; Apex OS is the source project and CI workflow name.

## Source-built iOS app and CI IPA

The GitHub Actions workflow [`.github/workflows/build-game-ipa.yml`](.github/workflows/build-game-ipa.yml) builds `ApexOS.app` from the Rust and Swift sources (`ios/Launcher.swift`, `ios/project.yml`, and `make-ios.sh`), embedding the precompiled game code from the tracked `game.wasm` LFS asset. It signs the app ad-hoc with `ios/ApexOS-sideload.entitlements` and uploads `GTA-V.ipa` plus `GTA-V.ipa.sha256` as the `Apex-OS-GTA-V-IPA` artifact for 7 days. The artifact and file names are retained for compatibility.

The source-built app's metadata is:

| Property | Value |
|---|---|
| Display name | GTAV RP |
| Version / build | 2.1 (21) |
| Minimum iOS | 16.0 |
| English localization entries | 485 |
| App icon images | 17 |

`PlayGTA5Native.app/` at the repository root is the committed upstream prebuilt app bundle, retained for reference and attribution. It is no longer packaged by the workflow; its compiled executable contains the upstream Mugoat UI.

## Repository layout

```text
.
├── .github/                  # issue templates and IPA workflow
├── assets/                   # icon and audio resources
├── docs/                     # build and installation guide
├── ios/                      # iOS project inputs
├── launcher/                 # macOS Swift launcher
├── PlayGTA5Native.app/       # committed upstream prebuilt app bundle
├── src/
├── tests/
├── tools/                    # downloader, IPA packager, utilities
├── vendor/wgpu-core/
├── Cargo.toml, Cargo.lock, build.rs
├── make-ios.sh, make-app.sh  # root-level build scripts
├── game.wasm                 # tracked Git LFS asset
├── README.md, CONTRIBUTING.md, LICENSE
└── .gitignore, .gitattributes
```

`game.wasm` at the root is a tracked Git LFS file, not a Cargo or workflow input. It is not deleted or changed by this cleanup.

## Build, install, and contribute

- [Building and installing](docs/build-and-installation.md)
- [Contributing](CONTRIBUTING.md)

The game data itself is not included. Use files you are authorized to use and follow the guide to import them into the app.

## License and attribution

This project is licensed under [GPL-3.0](LICENSE). It includes work from [Muguet](https://github.com/c22dev/muguet), originally created by Constantin Clerc. Preserve upstream attribution and all license notices when modifying or redistributing the project.
