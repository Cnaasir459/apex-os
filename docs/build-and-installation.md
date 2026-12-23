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
./make-ios.sh /path/to/game.wasm --ipa
# Or put ../game.wasm beside the checkout, or set MUGUET_GAME_WASM=/path/to/game.wasm
MUGUET_GAME_WASM=/path/to/game.wasm ./make-ios.sh --ipa

# Build and install to a connected, provisioned device
TEAM=YOUR_TEAM_ID ./make-ios.sh /path/to/game.zip --install
```

The input can be a standalone `.wasm` file or an archive containing `b/<build>/game.wasm`. During a local build, `make-ios.sh` runs:

1. `--patch` to apply source-level multiplayer hooks to the WebAssembly module.
2. `wasm-opt -O3` if available.
3. `--precompile-ios` to produce an `aarch64-apple-ios` precompiled module (`.cwasm`).
4. Embeds that precompiled code into the executable via `MUGUET_GAME_CODE`.

Never commit the archive, `game.wasm`, generated `.cwasm`, or other game data. `.wasm` and `.cwasm` are ignored by Git. The source-only build intentionally has no embedded game code: its launcher opens and can import game data, but Play remains disabled and the status shows game code missing. CI stays source-only because the private game module is not stored in the public repository; use the local path option above to produce an app with embedded game code.

The icon PNGs are compiled through `ios/Assets.xcassets/ControlIcons` and used by the Swift HUD editor and Rust touch overlay. The localization and ScriptHookVDotNet reference configuration JSON/text files are copied into the app resources. The script-hook manifest documents Windows-only DLL metadata; those DLLs are not bundled or executable on iOS.

`--ipa` creates `build/ApexOS.ipa` and `build/ApexOS.ipa.sha256`. Installation via `--install` needs an Apple developer team and a connected device.

The default bundle identifier is `com.apex.ios`, the display name is `APEX OS`, and the deployment target is iOS 15.0. `ios/project.yml` builds a minimal Xcode app bundle from `stub.c`, `LaunchScreen.storyboard`, and `Assets.xcassets`; its post-build script copies the cross-compiled Rust executable `target/ios/aarch64-apple-ios/release/apex-os` over the stub using `vtool`.

Windows and Linux cannot build the iOS app.

## GitHub Actions workflow

Open **Actions → Build APEX OS IPA → Run workflow** on `main`. This workflow runs only when manually dispatched, so ordinary pushes do not request a macOS runner. Choose `macos-15-intel` first to use a different standard runner pool from the ARM64 default; if it queues, retry with `macos-latest` or `macos-15`. Runner labels can reduce dependence on one pool, but GitHub capacity can still delay any hosted macOS job. Standard GitHub-hosted runners are free for public repositories. The dispatch form defaults to **game** mode. For that build, upload standalone `game.wasm` or a `game.zip` containing `b/<build>/game.wasm` as a release asset in a private GitHub repository, add a repository secret named `GAME_WASM_READ_TOKEN` with read-only access, and enter the private `owner/repository`, release tag, and exact asset filename. Missing game inputs now fail instead of silently producing a source-only IPA. Choose **source-only** explicitly if you want the launcher-only build.

The workflow:

- Checks out with `actions/checkout@v4` and `lfs: false`.
- Uses the selected standard GitHub-hosted macOS runner label (`macos-15-intel`, `macos-latest`, or `macos-15`), then installs Rust 1.98.1 with `aarch64-apple-ios` and XcodeGen.
- Caches `~/.cargo/registry`, `~/.cargo/git`, and `target/ios`.
- Runs `sh make-ios.sh --ipa` from source when manually dispatched. With the private release inputs, it downloads the standalone WASM to the ephemeral runner, precompiles and embeds it, then removes the input and precompile intermediates. With blank inputs, it makes a source-only build. The WASM is never checked into this repository or uploaded as a workflow artifact.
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

The repository does not include game data. The extracted data is roughly 20–22 GB, while the source-only CI IPA is only the app itself (roughly 7 MB, with no embedded game code or game data). Use a package that you are legally entitled to use.

### Supported auto-detected layouts

Put the extracted folders in the app's Files area (`Files → On My iPhone → APEX OS`, which is `Documents/`). Any of these layouts is detected automatically on launch, when the app becomes active again, or after tapping **Rescan Files Folder**:

```text
Documents/
└── game/                       # recommended
    ├── data/
    │   └── manifest.json
    └── b/
        └── <build>/
            ├── shaders/
            │   └── index.json
            └── game.wasm        # optional; not loaded alone on iOS
```

Equivalent layouts:

- `Documents/data/manifest.json` + `Documents/b/<build>/shaders/index.json`
- `Documents/<Any Immediate Folder>/data/manifest.json` + `Documents/<Any Immediate Folder>/b/<build>/shaders/index.json`
- `manifest.json` directly in `Documents/` or in an immediate child folder, with `b/<build>/shaders/index.json` beside it (instead of inside `data/`)

The scanner inspects directory metadata only, runs asynchronously with progress and cancellation, skips `saves`, `Mods`/`mods`, `missing-game-data`, `logs`, `data`, `b`, dot-folders, and symlinks as candidates, and stores the chosen folder in `Documents/game-folder.json`. It never reads full assets into RAM, copies, hashes, moves, or deletes files.

Validation requires both a valid `manifest.json` (all listed files present with matching sizes, subject to the documented optional web/dlc reconciliation and skipped directories) and a valid `b/<build>/shaders/index.json`. The launcher reports:

- **DATA READY** — manifest, listed files, and shader pack verified; shows folder path, layout, verified file count, total size, free storage, and verified resources.
- **DATA MISSING** — no extracted game folder found; shows exact Files paste steps and expected locations.
- **DATA INCOMPLETE** — first missing/mismatched resource, expected location, reason, expected/actual size when known, and corrective action.

The saved path is revalidated on restart; a valid sibling folder replaces a broken saved one. The **Import game data .zip** button remains available as an alternative for a complete archive containing `data/` and `b/`.

### Exact Files instructions

1. On a computer, extract your complete compatible game archive.
2. Open `Files → On My iPhone → APEX OS`.
3. Copy the extracted `data` and `b` folders into `On My iPhone → APEX OS → game` (recommended), or directly into `On My iPhone → APEX OS`.
4. Return to the launcher or tap **Rescan Files Folder**. Both `data/manifest.json` and `b/<build>/shaders/index.json` are required.

### Play requirements and build limits

- Folder detection and validation do not embed game code. **Play requires an IPA built with embedded game code** via `./make-ios.sh /path/to/game.zip --ipa` (or `--install`), using code you are authorized to use. On a source-only build (including the CI artifact), the launcher still detects/validates external data but **Play stays disabled** and explains why.
- A source-only build also does not load a standalone `game.wasm` pasted into Files: `make-ios.sh` builds with `--no-default-features` and this code path has no iOS runtime-code loader. Do not claim Play works from external game data alone.
- ZIP import writes data files and `b/<build>/shaders/` into `Documents/game`, then triggers a rescan. It does not install or load a standalone `game.wasm` on iOS; Play still requires game code embedded in the app build.

### Graphics, memory, and thermal expectations

- Default graphics settings and presets (Ultra Low, Low, Balanced, High, Custom) are conservative for iPhone 11 Pro (`iPhone12,3`, A13) and similar devices. Low is 50% scale at 30 FPS with minimal effects; Balanced is 65% at 60 FPS; High is more demanding and may throttle on A13.
- iOS controls usable RAM. Do not assume a fixed 3.7 GB usable RAM figure on a 4 GB device, and do not expect memory entitlements to increase RAM. Thermal throttling and memory pressure can lower sustained FPS on iPhone 11 Pro/A13 and newer devices.

### Mods and RPF troubleshooting

- This build has **no RPF or script mod replacement/mounting loader**; there is no pre-boot replacement mounting to validate. **Mods & Utilities** performs a read-only listing of `Documents/Mods` with type/size notes. Files are never mounted, patched, copied, moved, or deleted, and `.off` is not interpreted.
- Incompatible replacement RPF files should be removed from the game data folder. As a troubleshooting hint, a `v_int_44.rpf` that is far larger than the expected ~5.5 MB (for example ~43.3 MB) is suspicious, but size alone is not proof of corruption. Restore unmodified game files if the game shows a Fatal disc error (code -3). This app does not claim to prevent that error.

### iOS metadata

`ios/Info.plist` declares English as the development region and only localization (`en`), enables `UIFileSharingEnabled` and `LSSupportsOpeningDocumentsInPlace`, sets `CADisableMinimumFrameDurationOnPhone`, declares Extended Game Controller support, and keeps `NSLocalNetworkUsageDescription` because UDP multiplayer binds local sockets for LAN hosting and server connections.

### Future work

- Move lifecycle handling to `SceneDelegate` and add external-display support where appropriate.
- Add detailed NativeMallocTrack-inspired memory diagnostics beyond the current device-state/log screens.

## Prohibited assets and history

Do not commit or package third-party prebuilt application bundles, prebuilt game/web assets, game data, or torrent files. `.gitignore` excludes them and `.gitattributes` no longer defines Git LFS rules for them.

Removed files remain in earlier Git history; see the history note in the [README](../README.md).
