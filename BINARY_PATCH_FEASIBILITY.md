# Compiled-binary patch feasibility

## Current state

The baseline native executable is ARM64, Mach-O `MH_EXECUTE`, UUID `ba5df324899c316082adc520a1232517`, SHA-256 `3df825739ca7204a70cee2dc1e94a1dfffc9a4d7d17a11270ca0126e2ac7134c`. It retains a large symbol table and embedded strings. The Phase 1 patcher pins the IPA and executable hashes and currently patches the app `Info.plist`; it does not yet support Mach-O data or instruction edits.

Static symbols plus direct ARM64 `BL` decoding are enough to map launcher entry points, several online service functions, and the `OnlineAccount.prepareLaunch -> _PGSetOnlinePatches` call. They do not supply a complete disassembly, reliable function sizes, all indirect callers, or runtime behavior.

## Component feasibility

| Component | Direct-edit feasibility | Main risk | Present conclusion |
| --- | --- | --- | --- |
| App resources / `Info.plist` | High; Phase 1 patcher already guards exact bytes and hashes | Any bundle edit invalidates the original ad-hoc signature | Existing display-name patch is the only applied patch |
| UI asset/config resources | Usually high when a format-aware parser identifies the exact resource and its consumers | Asset catalogs/keyed archives may contain cross-references and versioned encodings | Inspect and patch one parsed resource at a time |
| Static URL literal in `__cstring` | Technically possible as an exact data patch | Unknown xrefs, length/termination, code signature; a shared string may affect more than one feature | Discord URL is a candidate only after xref resolution |
| Swift control-plane behavior | Possible in principle, but not safely bounded by symbols alone | Async closures, indirect dispatch, serialization contracts, authentication state | No patch candidate is approved |
| Native engine / gameplay behavior | Possible only with deep ARM64 analysis and strict regression coverage | ABI, session, relay, anti-integrity checks, engine state, frame/network side effects | Do not patch from the evidence available here |

## Required method for any future executable patch

1. Pin the exact baseline IPA and executable hashes; never edit either baseline in place.
2. Record the Mach-O UUID, architecture, section mapping and code-signature region for the exact baseline.
3. Use a working ARM64 disassembler/decompiler to identify the full function body, all direct and indirect callers, data xrefs, and register/argument meaning. Symbol starts alone are not a patch specification.
4. Define a manifest entry containing the baseline executable SHA-256, section and VM address, derived file offset, expected original bytes, replacement bytes, length, and rationale. Reject ambiguous or duplicate matches.
5. Apply to a separate copy, verify replacement bytes, verify unchanged bytes outside the declared range, and retain rollback bytes/hash.
6. Re-sign the app in the existing macOS workflow. Verify signature, entitlements, IPA structure, and that only the intended code/data region plus the embedded signature changed.
7. Install and smoke-test on device. For online changes, verify the account/control plane and separately verify engine handoff and real session/relay behavior.

The Phase 1 `tools/patch_ipa.py` should not be stretched into a blind executable editor. A later binary patcher should have a distinct manifest schema and tests for address-to-file-offset translation, ARM64 alignment, expected bytes, and failure cases.

## Handoff protection

Keep all of these embedded names and their producer/consumer behavior protected: `PG_ONLINE_NAME`, `PG_ONLINE_ID`, `PG_ONLINE_SERVER`, `PG_ONLINE_TICKET`, `PG_ONLINE_SESSION`, `PG_ONLINE_RELAY`, and `PG_ONLINE_RELAY_PORT`.

`OnlineAccount.prepareLaunch` at `0x1001d98cc` calls `clearEnvironment` and then `_PGSetOnlinePatches` at call site `0x1001d9aa0`. This call is a concrete ABI boundary. Neither its arguments nor the environment write sequence should be changed without full disassembly and end-to-end tests.

## Safest present candidate

The Discord invite string at file offset `0x311db70` is the narrowest *potential* functional edit because it is a static UI/community URL, with an adjacent `Theme.swift` marker. The binary does not yet prove its consumer xref or whether that literal is shared. No replacement destination was provided. Treat it as a low-blast-radius candidate pending xref resolution, not as a safe patch that is ready to apply.

The legacy account URL family is not a safe candidate: it feeds sign-in, device identity, config, friends, pack, challenge and integrity flows, then hands launch material to the native engine. The Render backend's compatibility was not revalidated in this binary-only pass.

## Verification performed and limits

- Read-only parsing confirmed the ARM64 Mach-O header, UUID, load-command/section map and symbol table.
- Direct `BL` instructions were decoded for the call edges documented in `BINARY_FUNCTION_MAP.md`.
- Legacy endpoint, `PG_ONLINE_*`, relay format, Discord, and source-marker strings were located in `__cstring`.
- No binary bytes, signing data, production IPA, or Git history were changed in this phase.
- No complete native disassembly, dynamic network capture, app runtime session, or device test was performed. Reports mark those questions unresolved rather than guessing.
