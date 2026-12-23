#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
app_source="$repo_root/PlayGTA5NativeEngine.app"
output_dir="${1:-$repo_root/build}"
ipa_path="$output_dir/GTA-V.ipa"

if [[ ! -d "$app_source" || ! -s "$app_source/Info.plist" ]]; then
  echo "Missing committed PlayGTA5NativeEngine app bundle: $app_source" >&2
  exit 1
fi
mkdir -p "$output_dir"

stage_dir="$(mktemp -d)"
trap 'rm -rf "$stage_dir"' EXIT
mkdir -p "$stage_dir/Payload"
ditto "$app_source" "$stage_dir/Payload/PlayGTA5NativeEngine.app"
app_path="$stage_dir/Payload/PlayGTA5NativeEngine.app"

entitlements="$repo_root/ios/ApexOS-sideload.entitlements"
if [[ ! -s "$entitlements" ]]; then
  echo "Missing entitlements file: $entitlements" >&2
  exit 1
fi

# Apply an ad-hoc signature with memory entitlements so the bundle preserves
# increased-memory-limit and extended-virtual-addressing.
codesign --force --deep --sign - --entitlements "$entitlements" --generate-entitlement-der --timestamp=none "$app_path"
codesign --verify --deep --strict "$app_path"
plutil -lint "$app_path/Info.plist"

rm -f "$ipa_path"
(cd "$stage_dir" && /usr/bin/zip -qry "$ipa_path" Payload)
unzip -t "$ipa_path"
shasum -a 256 "$ipa_path" > "$ipa_path.sha256"
du -h "$ipa_path"
