# Native Mach-O function map

## Target and method

Target: `PlayGTA5NativeEngine.app/PlayGTA5NativeEngine`, from the pinned v2.0.0 build 45 IPA.

- SHA-256: `3df825739ca7204a70cee2dc1e94a1dfffc9a4d7d17a11270ca0126e2ac7134c`
- Mach-O: thin 64-bit ARM64 `MH_EXECUTE`, UUID `ba5df324899c316082adc520a1232517`
- `__TEXT,__text`: VM address `0x100004000`, file offset `0x4000`, size `0x2ed7da0` (49,118,624 bytes)
- `__TEXT,__cstring`: VM address `0x1030f0000`, file offset `0x30f0000`, size `0x4e1d01` (5,119,233 bytes)
- `LC_SYMTAB`: 1,825,239 nlist records; symbol names remain available in the executable.

This pass parsed the Mach-O load commands and symbol table and decoded ARM64 direct `BL` targets in bounded windows around named Swift symbols. Reported call sites are observations from the file, not runtime traces. Swift symbols do not carry reliable function sizes here; a symbol start is exact, but a boundary inferred from the next symbol is only a search window. Register-indirect calls and all full control-flow paths have not been decompiled.

REA 7.2.0 is installed, but no REA analysis MCP tools are connected in this session. The native-analysis readiness command timed out. No new analyzer or engine was installed. Therefore this map does not present a full disassembly or claim complete call graphs.

## Launcher and navigation

| Symbol | Address | Evidence and role | Confidence |
| --- | ---: | --- | --- |
| `PlayGTA5NativeEngine.PortViewController.viewDidLoad()` | `0x10019cee4` | Main launcher construction. `BL` at `0x10019df78` (word `0x94001c64`) targets `refreshOnlineHome()` at `0x1001a5108`; `BL` at `0x10019e204` (word `0x94001f20`) targets `updateServerStatus(_:)` at `0x1001a5e84`. It also calls `HomeView` accessors and app settings/UI helpers. | High for symbols and direct calls; medium for full role |
| `PortViewController.onlinePrimary()` | `0x1001a4b0c` | Online action path. `BL` at `0x1001a4cec` (word `0x9400d0a5`) calls `OnlineAccount.refreshConfig(_:)` (`0x1001d8f80`); `BL` at `0x1001a4dac` (word `0x9400cdec`) calls `OnlineAccount.refreshPack` (`0x1001d855c`); `BL` at `0x1001a4fc8` (word `0x9400287c`) calls `startGame()` (`0x1001af1b8`). Other direct calls ask for the online touch scheme/mod state and offer pack installation. | High for direct calls |
| `PortViewController.refreshOnlineHome()` | `0x1001a5108` | Builds the online home state and calls `HomeView.setOnline(_:)` at `0x100126bc0`; reads account `playerId`, mode and portal state, and patch state. | High for direct calls |
| `HomeView.buildCards()` | `0x1001203b0` | Home card construction. `HomeView.showOnline(_:)` is at `0x100121da0`; `HomeView.tapped(_:)` is at `0x100122fa4`; `HomeView.openCardPage()` is at `0x100122858`. These symbols establish a card-based navigation layer. | High for symbols; medium for UI semantics |
| `FriendsViewController.viewDidLoad()` | `0x1001e3bb0` | Friends screen setup. Direct `BL` xrefs to `OnlineAccount.friends(action:name:id:)` (`0x1001dd98c`) occur at `0x1001e3db4` (word `0x97ffe6f6`) and in UI/action callback ranges at `0x1001e3e98`, `0x1001e428c`, `0x1001e56e0`, and `0x1001e59ac`. | High for symbols and direct calls |

## Account and portal functions

| Symbol | Address | Direct call evidence / role | Confidence |
| --- | ---: | --- | --- |
| `OnlinePortalSignIn.run(from:playtest:done:)` | `0x100204794` | Calls the portal sign-in object's `start(playtest:)` at `0x1002048d4`. The class also conforms to `ASWebAuthenticationSession` presentation-anchor APIs. | High |
| `OnlinePortalSignIn.start(playtest:)` | `0x1002048d4` | Calls `startURL` getter at `0x100204490`, builds online attestation data, then starts the browser authentication flow. | High for call edges; medium for full semantics |
| `OnlinePortalSignIn.register(code:playtest:)` | `0x100205860` | Calls `OnlineAccount.deviceKey()` and `OnlineAttest.build()`. | High for direct calls |
| `OnlineAccount.signIn(name:invite:reportPack:play:challenge:completion:)` | `0x1001da7f0` | Calls `deviceKey()` at `0x1001e6240` and `OnlineAttest.build()` at `0x1001f08e4`; a URLSession-style callback symbol follows at `0x1001dae38`. | High for symbols/calls; medium for request details |
| `OnlineAccount.refreshConfig(_:)` | `0x1001d8f80` | Account config refresh entry point. Its callback has a `Data?`, `URLResponse?`, `Error?` signature at `0x1001dfc18`; route string is listed in `ONLINE_PROTOCOL_MAP.md`. | High for method/callback shape |
| `OnlineAccount.friends(action:name:id:completion:)` | `0x1001dd98c` | Friends control-plane entry point. It calls `deviceKey()` and `OnlineAttest.build()`; its callback parses a `FriendsState` containing `Friend` records. | High for symbols/calls; medium for schema |
| `OnlineAccount.refreshPack(completion:)` | `0x1001d855c` | Online pack control-plane entry point. Its symbol graph includes a nested Codable `Answer` and a URLSession callback. | High for symbols; medium for schema |
| `OnlineAccount.prepareLaunch(log:done:)` | `0x1001d98cc` | Launch preparation. `BL` at `0x1001d9a98` (word `0x940035f5`) reaches `clearEnvironment()` (`0x1001e726c`); `BL` at `0x1001d9aa0` (word `0x97fa0fe2`) reaches `_PGSetOnlinePatches` (`0x10005da28`). Later direct calls build attestation and invoke the account challenge helper. | High for direct call targets; medium for full ordering/values |
| `OnlineAccount.finishLaunch(name:answer:log:done:)` | `0x1001dbf40` | Final launch/result processing. Direct calls include `deviceKey()` (`0x1001e6240`) and `OnlineAttest.build()` (`0x1001f08e4`). The exact setenv sequence and individual values require full disassembly. | High for symbols/calls; medium for handoff details |
| `OnlineAccount.ticket(in:)` | `0x1001e7cc4` | Ticket-related helper is present. The serialized filename literal `online-ticket.xml` is also present. The precise storage/read path is not established by symbol/string evidence alone. | Medium |

## Important call edges

```text
PortViewController.viewDidLoad
  ├─ refreshOnlineHome
  └─ updateServerStatus

PortViewController.onlinePrimary
  ├─ OnlineAccount.refreshConfig
  ├─ OnlineAccount.refreshPack
  ├─ askOnlineTouchScheme / askOnlineModsOff
  ├─ startGame
  └─ OnlinePackInstall.offer

OnlineAccount.prepareLaunch
  ├─ clearEnvironment
  ├─ _PGSetOnlinePatches
  ├─ deviceKey / OnlineAttest.build
  └─ challenge helper
```

The `PG_ONLINE_*` strings and call into `_PGSetOnlinePatches` make the launch bridge a high-sensitivity boundary. Do not patch it as a URL-redirection shortcut.

## Discord and community link

The Discord invite literal is at executable file offset `0x311db70` (VM address `0x10311db70`): `https://discord.gg/7suZ2FdXGt`. The Telegram URL immediately precedes it in `__cstring`. A nearby source marker is `PlayGTA5NativeEngine/Theme.swift`. This establishes a bundled UI/theme string, but not its exact xref or caller. No functional patch is proposed from this string alone.

## Limits

- The direct-call scan sees `BL` instructions only. It does not resolve `BLR`, Swift witness tables, Objective-C dispatch, async continuations, or all tail branches.
- The Mach-O retains symbols, but the binary-only environment did not provide a working full ARM64 disassembler/decompiler in this turn.
- A named function does not prove that it runs on a particular screen or that every request follows a single code path; runtime observation was not performed.
