# Native online protocol map

## Evidence basis

Target executable SHA-256: `3df825739ca7204a70cee2dc1e94a1dfffc9a4d7d17a11270ca0126e2ac7134c`.

This map combines literal strings, retained Swift symbols, and decoded direct call sites. A URL string proves the URL is embedded; a named method/callback supports a subsystem association. Neither alone proves a particular HTTP verb, complete JSON schema, or that every path is exercised at runtime. No network capture was performed.

## Control-plane paths

All URLs below point at the legacy `online.fivestarport.site` service. File offsets are in the executable.

| Path | Literal file offset | Associated code evidence | What is verified |
| --- | ---: | --- | --- |
| `/fso/signin` | `0x3114dd0` | `OnlinePortalSignIn.startURL` (`0x100204490`), `start(playtest:)` (`0x1002048d4`), `run(from:...)` (`0x100204794`) | Embedded portal URL and browser-auth flow symbols; exact callback parameters not decoded |
| `/fso/challenge` | `0x3115ab0` | `OnlineAccount.challenge` symbol around `0x1001e73f0`; `OnlineAttest` helpers | Embedded route and challenge helper; body/response field names are not fully known |
| `/fso/friends` | `0x3115120` | `OnlineAccount.friends(action:name:id:completion:)` (`0x1001dd98c`) | Friend-list/action model and `FriendsState`/`Friend` records exist; HTTP method and complete schema unknown |
| `/fso/pack` | `0x31154b0` | `OnlineAccount.refreshPack(completion:)` (`0x1001d855c`) | Pack refresh method and Codable `Answer` response type exist; fields and integrity rules not fully decoded |
| `/fso/account/config` | `0x31156f0` | `OnlineAccount.refreshConfig(_:)` (`0x1001d8f80`) | Account configuration refresh method; full request/response schema unknown |
| `/fso/integrity` | `0x3115da0` | `OnlineAttest` symbols (`post`, `build`, `renew`) and launch/sign-in call sites | Attestation/integrity route is embedded; cryptographic inputs and server verification contract are unknown |
| `/fso/account/device` | `0x3116ed0` | `OnlinePortalSignIn.register` (`0x100205860`), `OnlineAccount.deviceKey()` (`0x1001e6240`) | Device registration route and device-key use are supported by symbols; exact body unknown |
| `/fso/account/app` | `0x3116fe0` | Account-page/sign-in strings and portal helpers | Embedded account/app route; exact role in the flow is not yet proven |
| `/account` | `0x31157d0` | `OnlineAccount` and portal strings | Embedded account URL; no complete call-site map yet |

Other `fivestarport.site` strings include `/api/stats` (`0x3106190`), `/announcements.json` (`0x3106430`), `/api/game-files/report` (`0x3108da0`), `/game-files.json` (`0x3108dd0`), `/api/log` (`0x310f7d0`), `/mods/` (`0x3110c60`), `/report/` (`0x310f7a0`) and `/latest.json` (`0x311fd80`). These include game-file/telemetry/update surfaces and must not be treated as online session endpoints. DropDrive remains a game-file download surface only.

`online-ticket.xml` is present at file offset `0x3115800`. The binary contains an `OnlineAccount.ticket(in:)` helper at `0x1001e7cc4`; exact persistence and ticket fields remain unresolved.

## Authentication and identity

- `OnlinePortalSignIn` implements an `ASWebAuthenticationSession` presentation-anchor method and has `run`, `start`, `answered`, and `register` symbols. This is evidence for an iOS browser-authentication UI path.
- A separate `OnlineAccount.signIn(name:invite:reportPack:play:challenge:completion:)` method exists at `0x1001da7f0`. It calls the device-key and online-attestation helpers; a callback accepts Foundation `Data`, `URLResponse`, and `Error` values.
- Strings describe an account name, invite code, remembered device, and device registration. This supports an identity/account service distinct from the native game's session transport.
- No complete, verified request body, HTTP method, token lifetime, or browser callback parser was produced in this pass.

## Handoff into the native engine

Observed environment-key strings:

| Key | File offset |
| --- | ---: |
| `PG_ONLINE_NAME` | `0x3115bc3` |
| `PG_ONLINE_ID` | `0x3115bd2` |
| `PG_ONLINE_SERVER` | `0x3115be0` |
| `PG_ONLINE_TICKET` | `0x3115c00` |
| `PG_ONLINE_SESSION` | `0x3115c20` |
| `PG_ONLINE_RELAY` | `0x30f3529` |
| `PG_ONLINE_RELAY_PORT` | `0x30f3547` |

The native executable also contains the format string `-netrelayserveraddr=%s:%s` at file offset `0x30f355c` and the log text `Online: services at %s (%s), relay %s.` at `0x30f3591`. `OnlineAccount.prepareLaunch` at `0x1001d98cc` clears the environment and then calls `_PGSetOnlinePatches` at `0x10005da28` from call site `0x1001d9aa0` (instruction word `0x97fa0fe2`). This is strong evidence of a Swift-to-native launch/handoff boundary. The precise per-key values and write sites have not yet been decoded.

## Gameplay transport versus account service

The executable has engine symbols including `rage::rlSession::CmdHost`, `CmdJoin`, `CmdEstablish`, `CmdLeave`, `CmdMigrate`, `CmdSendInvites`, and `netRelayPresenceStats`. Alongside the relay environment keys and `-netrelayserveraddr` format string, this points to native engine session/relay machinery for gameplay transport. The HTTP account routes above are a separate control plane.

What remains unknown: the exact relay protocol, packet format, ports, encryption/authentication, session ticket encoding, and how a ticket is consumed by the engine. Strings and C++ symbol names do not establish successful multiplayer gameplay or a compatible replacement relay.

## Migration implications

Replacing a hostname alone is not established as sufficient. The client has multiple account, challenge, friend, pack, device and integrity paths, followed by a native engine handoff. A compatible replacement would need to preserve the expected request/response semantics and supply valid session/relay material. This pass did not revalidate the Render OpenAPI/WebSocket contract, so it makes no fresh compatibility claim about Render. Do not redirect these URLs until that contract comparison and the binary call-site work are complete.
