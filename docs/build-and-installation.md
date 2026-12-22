# Building and installation

## Requirements

Source builds require macOS with Xcode, its iOS SDK, Command Line Tools, Rust `1.98.1`, the `aarch64-apple-ios` target, and XcodeGen:

```sh
rustup toolchain install 1.98.1
rustup target add aarch64-apple-ios --toolchain 1.98.1
brew install xcodegen
```

`make-ios.sh` uses `xcodebuild`, `xcrun`, `swiftc`, and `codesign` from Xcode. `build.rs` compiles `ios/Launcher.swift` into the Rust binary for iOS, so the launcher is not listed as an Xcode source file. `wasm-opt` from Binaryen is optional and only used when building with a user-supplied game archive.

For macOS, `make-app.sh` builds `build/ApexOS.app` (see the script for its Xcode/Swift requirements).

## Build from source on macOS

Run commands from the repository root.

```sh
# Source-only host app and ad-hoc-signed IPA (no proprietary game data)
sh make-ios.sh --ipa

# Optional: embed game code AOT-precompiled from your own legally obtained archive
./make-ios.sh /path/to/game.zip --ipa

# Build and install to a connected, provisioned device
TEAM=YOUR_TEAM_ID ./make-ios.sh /path/to/game.zip --install
```

The archive must contain an entry matching `b/<build>/game.wasm`. During a local archive build, `make-ios.sh` runs:

1. `--patch` to apply source-level multiplayer hooks to the WebAssembly module.
2. `wasm-opt -O3` if available.
3. `--precompile-ios` to produce an `aarch64-apple-ios` precompiled module (`.cwasm`).
4. Embeds that precompiled code into the executable via `MUGUET_GAME_CODE`.

Never commit the archive, extracted `game.wasm`, generated `.cwasm`, or other game data. The source-only build intentionally has no embedded game code: its launcher opens and can import game data, but Play remains disabled and the status shows game code missing. Build with `<game.zip>` to produce an app with embedded game code.

`--ipa` creates `build/ApexOS.ipa` and `build/ApexOS.ipa.sha256`. Installation via `--install` needs an Apple developer team and a connected device.

The default bundle identifier is `com.apex.ios`, the display name is `APEX OS`, and the deployment target is iOS 15.0. `ios/project.yml` builds a minimal Xcode app bundle from `stub.c`, `LaunchScreen.storyboard`, and `Assets.xcassets`; its post-build script copies the cross-compiled Rust executable `target/ios/aarch64-apple-ios/release/apex-os` over the stub using `vtool`.

Windows and Linux cannot build the iOS app.

## GitHub Actions workflow

Open **Actions → Build APEX OS IPA → Run workflow** on `main` (the workflow also runs on pushes to `main`).

The workflow:

- Checks out with `actions/checkout@v4` and `lfs: false`.
- Installs Rust 1.98.1 with `aarch64-apple-ios` and XcodeGen on `macos-latest`.
- Caches `~/.cargo/registry`, `~/.cargo/git`, and `target/ios`.
- Runs `sh make-ios.sh --ipa` from source. No game archive is provided, so the CI artifact is a source-only host build with Play disabled and no embedded game code.
- Verifies the IPA exists, contains `Payload/ApexOS.app` with `Info.plist` and the `apex-os` executable, uses bundle identifier `com.apex.ios` with display name `APEX OS` and English localization, passes `codesign --verify`, carries the two sideload memory entitlements in its signed entitlement blob, and contains no prohibited prebuilt app resources or game data.
- Uploads `build/ApexOS.ipa` and `build/ApexOS.ipa.sha256` as the **APEX-OS-IPA** artifact for 7 days.

If compilation, packaging, signing verification, entitlement verification, content checks, or artifact upload fails, the workflow fails.

## Sideloading and signing limitations

The IPA is ad-hoc signed by `codesign --force --sign - --entitlements ios/ApexOS-sideload.entitlements --generate-entitlement-der`. That is not a substitute for a certificate/provisioning profile accepted by a stock device. Before installation, re-sign the IPA with a signing method your device accepts, or use `TEAM=... ./make-ios.sh ... --install`.

The sideload entitlements are:

- `com.apple.developer.kernel.extended-virtual-addressing`
- `com.apple.developer.kernel.increased-memory-limit`

The workflow verifies that both are present in the signed app. Re-signing tools or provisioning profiles may strip or reject them; without them the app may not launch or may have insufficient memory. Availability and behavior depend on the signing method and device.

## Install game data

The repository does not include game data. Use a package that you are legally entitled to use.

Expected layout:

```text
Documents/
└── game/
    ├── data/
    │   └── manifest.json
    └── b/
        └── <build>/
            ├── game.wasm        # required only when game code is not embedded
            └── shaders/
                └── index.json
```

On iOS, copy the extracted `data/` and `b/` folders into the app's Documents area (`On My iPhone → APEX OS`) via Files/Finder, or open the launcher and use **Import game data .zip** with a complete archive containing `data/` and `b/`. The launcher displays a missing-game-data state until required files are present. The "Quick setup" text in the launcher shows the same structure. Ensure enough free storage for extracted files and, for on-device import, the archive as well.

## Prohibited assets and history

Do not commit or package third-party prebuilt application bundles, prebuilt game/web assets, game data, or torrent files. `.gitignore` excludes them and `.gitattributes` no longer defines Git LFS rules for them.

Removed files remain in earlier Git history; see the history note in the [README](../README.md).
