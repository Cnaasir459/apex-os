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
   - `audio.rs`, `input.rs`, `touch.rs`, `pad.rs`, `config.rs`, `game_data.rs`, `game_folder.rs`, `mods.rs`, `import.rs`, `mp.rs`, and related modules handle audio, controls, configuration, folder detection, read-only mods inspection, game-data import, and multiplayer.
2. **SwiftUI launcher** (`ios/Launcher.swift`, `ios/OnlineClient.swift`):
   - `build.rs` compiles both Swift files with `swiftc` for `arm64-apple-ios15.0`, produces a static library, and links it into the Rust binary.
   - Rust calls the Swift entry point `muguet_show_launcher`; Swift calls Rust C-ABI functions such as `muguet_import`, `muguet_game_ready`, and `muguet_reload_settings`.
   - `Launcher.swift` is therefore active application code even though it is not listed in `ios/project.yml`.
   - `OnlineClient.swift` adds account registration/login, Keychain Bearer token storage, device registration, authenticated online room create/join, and the authenticated kick/ban WebSocket.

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

The workflow builds from source on `macos-latest` with Rust 1.98.1, installs XcodeGen, runs `sh make-ios.sh --ipa`, verifies the IPA bundle, `com.apex.ios` identifier, `APEX OS` display name, ad-hoc signature, and both sideload entitlements, and rejects artifacts containing prohibited prebuilt resources or game data. The CI artifact is a **source-only app build without embedded game code** (roughly 7 MB); it never includes the roughly 20–22 GB external game data. Its launcher scans and validates game data pasted into Files, but Play remains disabled until you build locally with your own compatible game archive using `./make-ios.sh /path/to/game.zip --ipa`.

### Online account validation workflow

`.github/workflows/swift-client.yml` runs on pull requests, pushes to `main`, and manual dispatches on `macos-15`. It typechecks and statically compiles `ios/Launcher.swift`, `ios/OnlineClient.swift`, and `ios/GameFiles.swift` with the iOS SDK, mirroring the `build.rs` compilation step, and runs `python3 tools/check-swift-invariants.py` for static invariants (no embedded tokens, required GET/SETUP/READY markers, auth endpoints). This validates Swift compilation and static checks only; it does not run the app on a device or simulate gameplay.

Note: `.github/workflows/build-game-ipa.yml` packages the already-committed `PlayGTA5NativeEngine.app` bundle (`tools/package-native-ipa.sh`) and does not rebuild the Rust/Swift sources. A fresh `./make-ios.sh ... --ipa` build on macOS is required for new Swift changes to be present in an IPA; that full build has not been run here.

## Online account and multiplayer control plane

The **Multiplayer** settings screen includes an **Online Account** card backed by `ios/OnlineClient.swift`:

- Register or sign in against the APEX-OS Online backend (`https://apex-online-server.onrender.com` by default, editable under **Server (Advanced)**).
- The Bearer token is stored in the iOS Keychain and restored/validated with `GET /auth/me` when the screen opens. The device is registered with `POST /auth/device`.
- Creating a room calls `POST /online/session/create` with the room code as `sessionName`, optional password, and max players. Joining resolves the entered room code to the newest matching session from `GET /online/sessions` and calls `POST /online/session/join`.
- The **Join** and **Public** room modes include a **Room Browser** backed by `GET /online/sessions`: refresh, loading/error states, room name, player count / max players, host marker (`YOUR ROOM` for the signed-in host), password lock indicator, and a red `FULL` state that disables joining. Full-room and wrong-password responses from the server (HTTP 400/403) are shown in the account status area. Room lists clear on sign-out and server switch.
- While signed in, the account card shows the live-feed status (`Connecting…`, `Connected`, `Reconnecting…`) and the Keychain token is restored on relaunch with `GET /auth/me`; an HTTP 401 clears the local session and asks you to sign in again.
- The client never sends a `playerId`; the backend derives `host` and `players` from the authenticated account behind the Bearer token.
- While signed in, the client connects to `/ws` with `Authorization: Bearer <token>`, sends `ping` heartbeats, and surfaces kick/ban notices delivered by server moderation.

This account layer is the authenticated session control plane. A successful create/join only means the room membership was accepted by the backend; it is **not** proof of in-game gameplay synchronization. In-game gameplay packets still use the existing local/LAN UDP transport (`mp.rs`); this repository does not implement or claim global GTA Online game-world networking.

## Game data and folder detection

Use only game data you are legally entitled to use. The repository does not provide it. The extracted game data is roughly 20–22 GB and is never bundled in the source repository, the GitHub Actions artifact, or the launcher.

### GET / SETUP / READY (DropDrive recommended)

The **Game Data** card now shows three stages:

1. **STAGE 1 • GET** — DropDrive is the recommended, default source (`https://dropdrive.rip/d/zGXipg51`). **DOWNLOAD FROM DROPDRIVE** opens that supplied landing page inside APEX-OS's integrated `WKWebView` browser (`DropDriveBrowserSheet` in `ios/GameFiles.swift`), never assuming the landing URL is a file. Alternative sources remain: **Import game data .zip** and copying an extracted `data` + `b` folder into `Files → On My iPhone → APEX OS → game` then **Rescan Files Folder**.
2. **STAGE 2 • SETUP** — shows *“Getting your game files... Downloading and unpacking.”*, download progress %, received / expected bytes, download cancel with resume data, unpack/import progress, errors, and recovery of a completed or partial download after relaunch. The WKDownload destination is `Documents/Downloads`; a second download never overwrites an existing archive (it gets a `-2` name), storage is checked before writing, and an archive is never silently replaced.
3. **STAGE 3 • READY** — locked until the game folder scan (manifest, every listed file, `b/<build>/shaders/index.json`) passes and the loader accepts the data. READY therefore requires extraction plus validation, not just a finished download.

Observed DropDrive host behavior (verified 2026-12-25; no values are hardcoded in the app beyond the public page URL and published size):

- The share page is HTML, not a direct file. Standard download requires an in-page proof-of-work challenge (SHA-256), a verification cookie from `POST /api/files/download-verification`, then `POST /api/files/zGXipg51/token` (valid 24 hours, `maxConcurrentDownloads: 1`) which redirects `/api/files/<id>/content` to a short-lived signed Cloudflare R2 URL. Tokens/signed URLs are temporary and are never stored in source.
- The R2 response advertises `Accept-Ranges: bytes`, `206` responses for byte ranges, `Content-Type: application/zip`, `Content-Disposition: attachment; filename="mirror.zip"`, size `19,908,380,705` bytes (19.91 GB), and a multipart ETag (38 parts) that is **not** a whole-file MD5/SHA-256. No trustworthy whole-file checksum is published, so the app does not invent one.
- **The archive is RAR5, not ZIP** (magic `52 61 72 21 1a 07 01 00`), with non-solid LZ/Huffman-compressed file headers (method 3 observed on `game.js`, `game.wasm`, shaders; headers are not encrypted). The Rust importer only handles ZIP. After the DropDrive download finishes, SETUP detects the RAR5 signature and explains that on-device unpacking is unavailable; the user must extract `mirror.zip` on a computer and copy `data/` + `b/` into the app via Files, or provide a compatible ZIP archive. Automatic ZIP extraction from a DropDrive download only runs when the magic bytes are actually a ZIP archive.
- DropDrive's “Premium” downloader uses the browser File System Access API, which is not available in WKWebView; the integrated browser uses the standard page download path. If DropDrive changes its page/anti-abuse checks or the session cookie is lost, reload the page; the app reports page/download errors without bypassing the site.

**SHARE THE GAME FILES** is present in the launcher but disabled and cannot be turned on: APEX-OS has no redistribution rights for GTA V content, so it does not seed or share game files. It may only be enabled for content legally authorized for redistribution.

### Automatic folder detection

On launch, when the app becomes active, and when you tap **Rescan Files Folder**, APEX OS asynchronously scans `Files → On My iPhone → APEX OS` (`Documents/`) using directory metadata only. It does not load the game into RAM, copy files, or hash full assets. The scan can be cancelled, and the detected folder is saved in `Documents/game-folder.json` and revalidated on later launches.

Supported layouts:

- `APEX OS/game/data/manifest.json` with `APEX OS/game/b/<build>/shaders/index.json` (recommended)
- `APEX OS/data/manifest.json` with `APEX OS/b/<build>/shaders/index.json`
- Any immediate child folder: `APEX OS/<Folder>/data/manifest.json` with `APEX OS/<Folder>/b/<build>/shaders/index.json`
- The same three positions where `manifest.json` sits directly in the extracted folder root instead of `data/`

Directories named `saves`, `Mods`/`mods`, `missing-game-data`, `logs`, `data`, `b`, dot-folders, and symlinks are skipped as candidate game folders. User files are left untouched.

For each candidate, validation checks that the manifest is present and valid (64 MB safety limit), every listed file exists with the expected size, and a shader pack exists at `b/<build>/shaders/index.json` with a valid non-empty JSON object. Optional non-final web documentation entries and `dlcList.xml` size differences are reconciled in the runtime manifest, and `env_test`/`verityradio` directories are skipped. A manifest alone never counts as ready.

Launcher status values:

- **DATA READY**: manifest and listed game files verified plus a valid shader pack. The Game Data card shows the detected path, layout, file count, total size, free storage, and verified resources.
- **DATA MISSING**: no candidate folder was found. The card shows the exact Files steps and expected locations.
- **DATA INCOMPLETE**: a folder was found but validation failed. The card reports the first missing or mismatched resource, its expected location, reason, sizes where relevant, and corrective action.

Play additionally requires an app build with embedded game code. A source-only build (`sh make-ios.sh --ipa`) validates and detects external game data, but **Play stays disabled** because no game code is embedded. Build with `./make-ios.sh /path/to/game.zip --ipa` using game code you are legally allowed to use. External game data is never embedded into the IPA.

### Alternative: ZIP import

Open the launcher and use **Import game data .zip** with a complete archive containing `data/` and `b/`. ZIP import extracts the data files and `b/<build>/shaders/` into `Documents/game` (or a legacy `game/gamedat`), then the launcher rescans. iOS import does not install or run a standalone `game.wasm`; Play still needs game code embedded at build time. Automatic detection never copies or extracts anything; ZIP import is the only path that writes game data.

### Files paste instructions

1. On a computer, extract your complete compatible game archive.
2. Open `Files → On My iPhone → APEX OS`.
3. Copy the extracted `data` folder and `b` folder into `On My iPhone → APEX OS → game` (recommended), or directly into `On My iPhone → APEX OS`.
4. Return to APEX OS or tap **Rescan Files Folder**. Both `data/manifest.json` and `b/<build>/shaders/index.json` are required.

On-device extraction needs temporary space for both the archive and extracted files; extracting on a computer first needs space only for the extracted data.

### Mods, incompatible RPF files, and known limits

- This build has **no RPF or script mod replacement/mounting loader**. `Documents/Mods` is inspected read-only in **Mods & Utilities**; files are listed with type/size messages and are never mounted, patched, copied, moved, or deleted. `.off` is not interpreted because no mod loader exists.
- A suspicious `.rpf` such as a `v_int_44.rpf` replacement far larger than the expected ~5.5 MB (for example ~43.3 MB) is a warning sign, but size alone is not proof of corruption. Keep incompatible modded RPF files out of the game data folder; if the game reports a Fatal disc error (code -3), restore unmodified game files. This app does not claim to prevent that error.
- Device performance is not guaranteed. On iPhone 11 Pro (`iPhone12,3`, A13) and newer devices, iOS decides how much RAM is usable; a fixed ~3.7 GB usable-RAM figure is **not** guaranteed, and memory entitlements do not increase device RAM. Thermal throttling and memory pressure can reduce FPS. Graphics presets default conservatively (Ultra Low, Low, Balanced, High, Custom).
- `NSLocalNetworkUsageDescription` is kept because UDP multiplayer really binds local sockets for LAN hosting and server connections.

### Planned work

- Move app lifecycle handling to `SceneDelegate` and add external-display support where appropriate.
- Add deeper NativeMallocTrack-inspired memory diagnostics on top of the existing logs and device-state screen.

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
