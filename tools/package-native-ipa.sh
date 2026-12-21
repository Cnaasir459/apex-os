#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
app_source="$repo_root/ApexOS.app"
output_dir="${1:-$repo_root/build}"
ipa_path="$output_dir/GTA-V.ipa"

if [[ ! -d "$app_source" || ! -s "$app_source/Info.plist" ]]; then
  echo "Missing committed Apex OS app bundle: $app_source" >&2
  exit 1
fi

mkdir -p "$output_dir"
stage_dir="$(mktemp -d)"
trap 'rm -rf "$stage_dir"' EXIT
mkdir -p "$stage_dir/Payload"

ditto "$app_source" "$stage_dir/Payload/ApexOS.app"
app_path="$stage_dir/Payload/ApexOS.app"

# Compile the checked-in launch screen into the committed app bundle. The
# launcher executable stays byte-for-byte intact; this only updates UI assets.
xcrun ibtool --errors --warnings --notices \
  --compile "$app_path/LaunchScreen.storyboardc" "$repo_root/ios/LaunchScreen.storyboard"
python3 - "$app_path/Info.plist" <<'PY'
import plistlib
import sys

path = sys.argv[1]
with open(path, "rb") as source:
    info = plistlib.load(source)
info.pop("UILaunchScreen", None)
info["UILaunchStoryboardName"] = "LaunchScreen"
with open(path, "wb") as destination:
    plistlib.dump(info, destination, fmt=plistlib.FMT_XML, sort_keys=False)
PY

# Apply an ad-hoc signature so the bundle is internally signed without a
# developer certificate. Device installation may still require re-signing.
codesign --force --deep --sign - --timestamp=none "$app_path"
codesign --verify --deep --strict "$app_path"
plutil -lint "$app_path/Info.plist"

rm -f "$ipa_path"
(cd "$stage_dir" && /usr/bin/zip -qry "$ipa_path" Payload)
unzip -t "$ipa_path"
shasum -a 256 "$ipa_path" > "$ipa_path.sha256"
du -h "$ipa_path"
