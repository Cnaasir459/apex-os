# Building and installation

## Requirements

For source builds, use macOS with Xcode and its iOS SDK, Command Line Tools, Rust 1.98.1, the `aarch64-apple-ios` target, and XcodeGen. Install the Rust toolchain and generator with:

```sh
rustup toolchain install 1.98.1
rustup target add aarch64-apple-ios --toolchain 1.98.1
brew install xcodegen
```

`make-ios.sh` uses `xcodebuild`, `xcrun`, `swiftc`, and codesign from Xcode. `wasm-opt` from Binaryen is optional; when present it optimizes game code during iOS builds.

## Build from source

Run commands from the repository root. Supply a game archive containing `b/<build>/game.wasm` to build an app with game code:

```sh
# Build an ad-hoc-signed IPA from the Rust/iOS sources
./make-ios.sh /path/to/game.zip --ipa

# Or build and install to a connected, provisioned device
TEAM=YOUR_TEAM_ID ./make-ios.sh /path/to/game.zip --install

# Build without embedding game code
./make-ios.sh --ipa

# Build the macOS app; an optional game.wasm or game.zip embeds game code
./make-app.sh
./make-app.sh /path/to/game.zip
```

The iOS build uses `ios/Launcher.swift` and the XcodeGen specification in `ios/project.yml`. `--ipa` creates `build/ApexOS.ipa`; installation via `--install` needs a configured Apple development team and a connected device. The macOS script creates `build/ApexOS.app`. The separate `PlayGTA5Native.app/` bundle is the committed upstream prebuilt reference app and is not used by the source build or the GitHub Actions workflow.

## Build the iOS app with GitHub Actions

Open **Actions → Build and package GTAV RP IPA → Run workflow** on the repository's `main` branch. The workflow installs Rust 1.98.1 with the iOS target and XcodeGen, pulls the tracked `game.wasm` LFS asset, builds `ApexOS.app` from source with `make-ios.sh game.wasm --ipa` so the precompiled game code is embedded, verifies the signed app and entitlements, and uploads the `Apex-OS-GTA-V-IPA` artifact within 7 days; it contains `GTA-V.ipa` and `GTA-V.ipa.sha256`. Game data and shaders are not embedded, so import them in the app after installation.

The workflow's ad-hoc signature is not a substitute for signing with a certificate/profile accepted by the target device. Before installation, re-sign or import the IPA through a trusted sideloading tool, and retain the app's required entitlements. Availability and behavior depend on the signing method and device.

## Install game data

The repository does not include game data. Use a game data package that you are authorized to use. For direct file copy, extract the archive on a computer and copy its `data/` and `b/` directories into `Documents/game/` using Files or Finder file sharing. On iOS, this is the app's Documents area; its visible folder label depends on the installed bundle.

```text
Documents/
└── game/
    ├── data/
    └── b/
        └── <build>/
            ├── game.wasm
            └── shaders/
                └── index.json
```

Alternatively, open GTAV RP and use **Import game data .zip**. The app expects the data and shader pack in that layout; the build code is required when the app was built without embedded game code. Ensure enough free storage for both the extracted files and, if importing on-device, the archive during extraction.

## Root game.wasm note

The root `game.wasm` is stored in Git LFS and resolves to a 63,201,802-byte object. It is not read implicitly by `Cargo.toml`, `build.rs`, either build script, or the IPA workflow. The scripts accept a WASM file as an explicit input, but no repository reference selects this root file by default. Keep or remove this tracked asset only as a deliberate repository-maintenance decision; `.gitignore` already excludes untracked `*.wasm` files.
