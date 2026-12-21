#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
app_source="$repo_root/PlayGTA5Native.app"
output_dir="${1:-$repo_root/build}"
ipa_path="$output_dir/GTA-V.ipa"

date -u '+[%Y-%m-%dT%H:%M:%SZ] Checking app bundle and output paths'
if [[ ! -d "$app_source" || ! -s "$app_source/Info.plist" ]]; then
  echo "Missing committed PlayGTA5Native app bundle: $app_source" >&2
  exit 1
fi
mkdir -p "$output_dir"
date -u '+[%Y-%m-%dT%H:%M:%SZ] Finished checking app bundle and output paths'

stage_dir="$(mktemp -d)"
trap 'rm -rf "$stage_dir"' EXIT
mkdir -p "$stage_dir/Payload"
date -u '+[%Y-%m-%dT%H:%M:%SZ] Starting app bundle copy'
ditto "$app_source" "$stage_dir/Payload/PlayGTA5Native.app"
app_path="$stage_dir/Payload/PlayGTA5Native.app"
date -u '+[%Y-%m-%dT%H:%M:%SZ] Finished app bundle copy'

entitlements="$repo_root/ios/ApexOS-sideload.entitlements"
date -u '+[%Y-%m-%dT%H:%M:%SZ] Checking entitlements'
if [[ ! -s "$entitlements" ]]; then
  echo "Missing entitlements file: $entitlements" >&2
  exit 1
fi
date -u '+[%Y-%m-%dT%H:%M:%SZ] Finished checking entitlements'

# Apply an ad-hoc signature with memory entitlements so the bundle preserves
# increased-memory-limit and extended-virtual-addressing.
date -u '+[%Y-%m-%dT%H:%M:%SZ] Starting app bundle signing'
codesign --force --deep --sign - --entitlements "$entitlements" --generate-entitlement-der --timestamp=none "$app_path"
date -u '+[%Y-%m-%dT%H:%M:%SZ] Finished app bundle signing'
date -u '+[%Y-%m-%dT%H:%M:%SZ] Starting signature verification'
codesign --verify --deep --strict "$app_path"
date -u '+[%Y-%m-%dT%H:%M:%SZ] Finished signature verification'
date -u '+[%Y-%m-%dT%H:%M:%SZ] Starting Info.plist validation'
plutil -lint "$app_path/Info.plist"
date -u '+[%Y-%m-%dT%H:%M:%SZ] Finished Info.plist validation'

rm -f "$ipa_path"
date -u '+[%Y-%m-%dT%H:%M:%SZ] Starting IPA archive creation'
(cd "$stage_dir" && /usr/bin/zip -qry "$ipa_path" Payload)
date -u '+[%Y-%m-%dT%H:%M:%SZ] Finished IPA archive creation'
date -u '+[%Y-%m-%dT%H:%M:%SZ] Starting IPA archive integrity check'
unzip -t "$ipa_path"
date -u '+[%Y-%m-%dT%H:%M:%SZ] Finished IPA archive integrity check'
date -u '+[%Y-%m-%dT%H:%M:%SZ] Starting IPA checksum generation'
shasum -a 256 "$ipa_path" > "$ipa_path.sha256"
date -u '+[%Y-%m-%dT%H:%M:%SZ] Finished IPA checksum generation'
du -h "$ipa_path"
date -u '+[%Y-%m-%dT%H:%M:%SZ] IPA packaging complete'
