# Native binary patch candidates

No functional binary patch was applied. Candidates are ranked by blast radius and evidence completeness.

## Candidate A — Discord community URL literal

**Status:** strongest low-blast-radius candidate for a later, isolated UI change; not yet patch-ready.

- **String site:** executable file offset `0x311db70`, VM address `0x10311db70`.
- **Current bytes:** `https://discord.gg/7suZ2FdXGt` followed by a NUL terminator.
- **Nearby source marker:** `PlayGTA5NativeEngine/Theme.swift`; a Telegram URL is adjacent.
- **Function/symbol:** no function address or caller is proven yet. The string's consumer xref was not resolved, so the function field is **unknown**, not guessed.
- **Relevant instructions:** none can be attributed to this URL yet. The address is a data literal in `__TEXT,__cstring`, not an instruction range.
- **Expected behavior:** changing only this literal would change the destination opened by whichever UI component consumes it. No new destination was supplied, and no change was made.
- **Dependencies/side effects:** it should not require changing account APIs or `PG_ONLINE_*` values if the xref confirms a UI-only link. The executable's code signature must be replaced after any executable-byte edit.
- **Exact requirements before patch:** resolve every xref to the literal, establish the owning UI action and whether it is shared, choose the replacement URL, ensure a safe NUL-terminated layout (or move the string only with a verified reference patch), and add exact expected-byte/hash guards to the manifest.
- **Verification:** compare all non-target bytes; verify every xref resolves to the expected new string; re-sign; inspect the opened URL on device; rerun launch/account smoke checks and verify the native executable handoff is unchanged.
- **Safety conclusion:** data-only makes this narrower than changing account logic, and it is isolated from the known launch bridge by intent. It is not proven safe until xrefs and the owning action are resolved.

## Candidate B — Redirect the legacy online control plane

**Status:** reject for now; incompatible/unknown contract and high blast radius.

- **Relevant methods:** `OnlinePortalSignIn.startURL` (`0x100204490`), `OnlineAccount.signIn` (`0x1001da7f0`), `refreshConfig` (`0x1001d8f80`), `friends` (`0x1001dd98c`), `refreshPack` (`0x1001d855c`), `challenge` (around `0x1001e73f0`), `OnlineAttest` helpers and account/device routes.
- **Instructions:** these are distinct Swift call paths and static URL literals; no single URL or call patch can be assumed to migrate them all.
- **Expected behavior:** account authentication, device registration, config, friend state, pack agreement and attestation would all need compatible responses. A successful HTTP health request would not establish session-ticket or gameplay-relay compatibility.
- **Dependencies/side effects:** response schemas, signed/attested fields, ticket format, engine handoff keys, and native session/relay remain coupled.
- **Requirements/verification:** protocol-by-protocol contract match, xref map, preserving handoff values, test server fixtures, and end-to-end device tests. Hostname replacement alone is not acceptable.
- **Safety conclusion:** unsafe to patch until a complete compatible service contract is proven.

## Candidate C — Modify `_PGSetOnlinePatches` or launch handoff

**Status:** reject; critical boundary.

- **Function/symbol:** `OnlineAccount.prepareLaunch` at `0x1001d98cc`; direct call site `0x1001d9aa0`, opcode `0x97fa0fe2`, target `_PGSetOnlinePatches` at `0x10005da28`.
- **Expected behavior:** configures native online patch/session state while preparation also clears prior environment state and builds attestation/challenge data.
- **Dependencies/side effects:** online state and the `PG_ONLINE_*` keys cross from Swift into the native engine. Any change may prevent startup or cause session authentication/relay failures.
- **Requirements/verification:** no patch without full disassembly, argument/register proof, all caller/callee analysis and device tests covering story mode and online launch.
- **Safety conclusion:** not safe for a URL redirect or speculative rewrite.

## Adjacent asset-server path — not an online-service candidate

`GameSettings.assetServer` getter at `0x10010cf00` is called from launcher status code, including `PortViewController.updateServerStatus` at `0x1001a5e84`. Its name and surrounding game-file resources indicate the asset/download path. Keep it dedicated to game-file downloads; do not use it as a shortcut for account/session APIs.
