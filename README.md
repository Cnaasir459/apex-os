# APEX OS

[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-blue.svg)](LICENSE)

APEX OS is an independently source-built iOS/iPadOS (and macOS) application that provides its own English launcher and a Rust-based WebAssembly runtime for compatible, separately supplied game data. It is based on work from [Muguet](https://github.com/c22dev/muguet) by Constantin Clerc (c22dev) and is licensed under GPL-3.0-or-later.

This repository contains **source code**, not a prebuilt application. It does not include or download third-party compiled apps, game executables, game data, or torrents.

> Build verification and IPA packaging are automated, but CI does not prove that gameplay works on a device. Playability depends on the device, signing method/entitlements, and compatible game data that you are legally allowed to use.

## Architecture

APEX OS has two cooperating layers that are compiled into one native executable:

1. **Rust host and runtime** (`src/`):
   - `main.rs` is the real process entry point.
   - `app.rs` runs the `winit` event loop and presents the game surface.
   - `gpu.rs` implements the Metal/wgpu command backend; `wasmtime` executes/precompiled game WebAssembly.
   - `audio.rs`, `input.rs`, `touch.rs`, `pad.rs`, `config.rs`, `import.rs`, `mp.rs`, and related modules handle audio, controls, configuration, game-data import, and multiplayer.
2. **SwiftUI launcher** (`ios/Launcher.swift`):
   - `build.rs` compiles it with `swiftc` for `arm64-apple-ios15.0`, produces a static library, and links it into the Rust binary.
   - Rust calls the Swift entry point `muguet_show_launcher`; Swift calls Rust C-ABI functions such as `muguet_import`, `muguet_game_ready`, and `muguet_reload_settings`.
   - `Launcher.swift` is therefore active application code even though it is not listed in `ios/project.yml`.

### iOS build pipeline

- `make-ios.sh` cross-compiles the Rust binary for `aarch64-apple-ios` into `target/ios/`.
- `ios/project.yml` defines a minimal Xcode application target (`stub.c`, `LaunchScreen.storyboard`, `Assets.xcassets`). Its post-build script uses `vtool` to replace the stub executable with `target/ios/aarch64-apple-ios/release/apex-os`.
- With `--ipa`, the app is built with code signing disabled by Xcode, then ad-hoc signed with `ios/ApexOS-sideload.entitlements`, verified with `codesign`, packaged as `build/ApexOS.ipa`, and checksummed as `build/ApexOS.ipa.sha256`.
- Optional game code: when a game archive is supplied to `make-ios.sh`, its `b/<build>/game.wasm` is patched, optionally optimized with `wasm-opt`, AOT-precompiled for iOS, and embedded in the executable through `MUGUET_GAME_CODE`. CI does **not** supply or bundle game data.

## Requirements for a source build

- macOS with Xcode and its iOS SDK/Command Line Tools
- Rust `1.98.1` with the `aarch64-apple-ios` target
- `xcodegen` (`brew install xcodegen`)
- Optional: `wasm-opt` from Binaryen for extra game-code optimization

```sh
rustup toolchain install 1.98.1
rustup target add aarch64-apple-ios --toolchain 1.98.1
brew install xcodegen
```

Windows and Linux cannot produce the iOS IPA; use macOS or the GitHub Actions workflow.

## Build from source

Run from the repository root:

```sh
# Source-only host app (launcher works; Play stays disabled until built with game code)
sh make-ios.sh --ipa

# Optional local AOT precompilation of game data you are legally allowed to use
./make-ios.sh /path/to/game.zip --ipa

# Build and install to a connected, provisioned device
TEAM=YOUR_TEAM_ID ./make-ios.sh /path/to/game.zip --install

# macOS app
./make-app.sh
```

`./make-ios.sh <game.zip> --ipa` expects an archive containing `b/<build>/game.wasm` and prepares that code locally. Never commit the archive, extracted `game.wasm`, generated `game.cwasm`, or any game data.

The default bundle identifier is `com.apex.ios` (override with `BUNDLE_ID=...`). The display name is `APEX OS`.

## GitHub Actions artifact

1. Open the repository's **Actions** tab.
2. Select **Build APEX OS IPA** and choose **Run workflow** on `main` (runs also trigger on pushes to `main`).
3. Download the **APEX-OS-IPA** artifact within its 7-day retention window.
4. It contains `build/ApexOS.ipa` and `build/ApexOS.ipa.sha256`.

The workflow builds from source on `macos-latest` with Rust 1.98.1, installs XcodeGen, runs `sh make-ios.sh --ipa`, verifies the IPA bundle, `com.apex.ios` identifier, `APEX OS` display name, ad-hoc signature, and both sideload entitlements, and rejects artifacts containing prohibited prebuilt resources or game data. The CI artifact is a **source-only host build without embedded game code**: its Play button remains disabled until you build locally with your own compatible game archive. CI does not bundle game data.

## Game data and import

Use only game data you are legally entitled to use. The repository does not provide it.

- The app looks for `Documents/game/data/manifest.json`, `Documents/game/b/<build>/shaders/index.json`, and (when the app was not built with embedded game code) `Documents/game/b/<build>/game.wasm`.
- On iOS, open the launcher and use **Import game data .zip** with a complete archive containing `data/` and `b/`, or copy the extracted folders into the app's Documents area via Files/Finder.
- `game_ready()` and the launcher UI show a missing-game-data state until the required files are present. A source-only build additionally shows that game code is missing.

## Sideloading and signing limitations

The IPA produced by `make-ios.sh --ipa` is ad-hoc signed and is not signed with an Apple-issued certificate/provisioning profile accepted by a stock device. To install it on a device you must re-sign it with a signing method your device accepts (or build/install with `TEAM=... ./make-ios.sh ... --install`).

The sideload build requests these entitlements:

- `com.apple.developer.kernel.extended-virtual-addressing`
- `com.apple.developer.kernel.increased-memory-limit`

The CI workflow verifies that both are present in the signed app's entitlement blob. Some signing methods strip or reject these entitlements; without them the app may fail to launch or may be limited to less memory. Re-signing behavior and device compatibility are not guaranteed.

## Copyright and third-party boundaries

- Prebuilt third-party application bundles (`PlayGTA5Native.app/`, `PlayGTA5NativeEngine.app/`), their binaries, `Assets.car`, `shaders-iphoneos.metallib`, proprietary fonts, and `.lproj` resources must not be committed, embedded, or packaged.
- `game.wasm`, `*.cwasm`, game data, and `.torrent` files are prohibited from the repository and release artifacts.
- Do not introduce copyrighted game assets or proprietary resources. APEX OS is not affiliated with or endorsed by Rockstar Games or Take-Two Interactive.
- Upstream Muguet attribution and GPL-3.0 notices must be preserved.

### Repository history note

Earlier commits in this repository's history still contain removed prebuilt application bundles, game data, and torrent files. The current tree no longer tracks them, and the build workflow rejects them, but deleting files in a new commit does not erase old objects. Publishing a fully clean history requires a coordinated history rewrite and force-push, which is not performed automatically.

## Documentation

- [Building and installation](docs/build-and-installation.md)
- [Contributing](CONTRIBUTING.md)
- [License](LICENSE)
