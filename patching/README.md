# Existing IPA patching

`manifest.json` pins the inspected baseline IPA and its native executable. The first patch changes only `CFBundleDisplayName` in the app's `Info.plist` (`GTA V Port` → `APEX-OS`). It leaves the Mach-O bytes, including all `PG_ONLINE_*` launch settings, unchanged.

The patcher validates the whole input IPA hash, the executable hash, the target resource hash, and one exact byte sequence before writing a new output. It refuses an existing output path and never overwrites the input. Rollback creates a second output IPA from a previously patched IPA and requires the patched resource hash and unchanged executable hash.

Example:

```text
python3 tools/patch_ipa.py apply --input baseline.ipa --output patched-unsigned.ipa
python3 tools/patch_ipa.py rollback --input patched-signed-or-unsigned.ipa --output rolled-back.ipa
```

Changing any app bundle resource invalidates the original code signature. The patcher deliberately does not claim the result is installable. The macOS workflow re-signs the app and verifies the signature; it requires a matching iOS distribution/development certificate and provisioning profile in repository Actions secrets. The inspected baseline has no embedded provisioning profile and its Mach-O signature is ad-hoc, so it cannot simply retain its original signature after patching.

## Signing secrets for the workflow

- `IOS_P12_BASE64`: base64-encoded signing certificate and private key.
- `IOS_P12_PASSWORD`: password for the P12 file.
- `IOS_PROVISION_PROFILE_BASE64`: base64-encoded provisioning profile for `io.github.playgta5ios.app`.
- `IOS_SIGNING_IDENTITY`: exact signing identity name available from the imported certificate.

The provisioning profile must authorize the app's required entitlements. The workflow preserves the two entitlements found in the inspected baseline: increased memory limit and extended virtual addressing. Do not add admin/server secrets to the client or IPA.

The workflow downloads a baseline from a GitHub Release in this repository. Upload the exact baseline IPA as a release asset first. The workflow's pinned manifest hash makes a different IPA fail closed.
