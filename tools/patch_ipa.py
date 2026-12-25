#!/usr/bin/env python3
"""Apply or roll back manifest-guarded, resource-only IPA patches."""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import sys
import tempfile
import zipfile
from pathlib import Path


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def fail(message: str) -> "NoReturn":
    raise SystemExit(f"patch_ipa: {message}")


def read_manifest(path: Path) -> dict:
    try:
        result = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        fail(f"cannot read manifest: {exc}")
    if result.get("schemaVersion") != 1:
        fail("unsupported manifest schemaVersion")
    return result


def entry_bytes(archive: zipfile.ZipFile, name: str) -> bytes:
    matches = [item for item in archive.infolist() if item.filename == name]
    if len(matches) != 1:
        fail(f"expected exactly one ZIP entry {name!r}, found {len(matches)}")
    try:
        return archive.read(matches[0])
    except (OSError, RuntimeError, zipfile.BadZipFile) as exc:
        fail(f"cannot read ZIP entry {name!r}: {exc}")


def replace_once(data: bytes, old: bytes, new: bytes, label: str) -> bytes:
    count = data.count(old)
    if count != 1:
        fail(f"{label}: expected one exact byte sequence, found {count}")
    return data.replace(old, new, 1)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("mode", choices=("apply", "rollback"))
    parser.add_argument("--input", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--manifest", default=Path("patching/manifest.json"), type=Path)
    args = parser.parse_args()

    source = args.input.resolve(strict=True)
    output = args.output.resolve()
    if source == output:
        fail("input and output must be different paths; baseline is never overwritten")
    if output.exists():
        fail(f"output already exists: {output}")
    output.parent.mkdir(parents=True, exist_ok=True)

    manifest = read_manifest(args.manifest)
    if len(manifest.get("patches", [])) != 1:
        fail("this patcher version requires exactly one manifest patch")
    patch = manifest["patches"][0]
    old = patch["oldBytes"].encode("utf-8")
    new = patch["newBytes"].encode("utf-8")
    expected_target = patch["expectedFileSha256"] if args.mode == "apply" else patch["patchedFileSha256"]
    expected_result = patch["patchedFileSha256"] if args.mode == "apply" else patch["expectedFileSha256"]
    source_hash = sha256(source.read_bytes())

    if args.mode == "apply" and source_hash != manifest["baselineIpaSha256"]:
        fail(f"baseline IPA hash mismatch: expected {manifest['baselineIpaSha256']}, got {source_hash}")

    tmp_name: str | None = None
    try:
        with zipfile.ZipFile(source, "r") as zin:
            names = [item.filename for item in zin.infolist()]
            if len(names) != len(set(names)):
                fail("input IPA contains duplicate ZIP entry names")
            binary = entry_bytes(zin, manifest["mainExecutablePath"])
            if sha256(binary) != manifest["mainExecutableSha256"]:
                fail("main executable hash mismatch; refusing to patch this baseline")

            target = entry_bytes(zin, patch["entry"])
            if sha256(target) != expected_target:
                fail(f"target resource hash mismatch for {patch['entry']}")
            modified = replace_once(target, old if args.mode == "apply" else new,
                                    new if args.mode == "apply" else old, patch["id"])
            if sha256(modified) != expected_result:
                fail("resulting resource hash does not match the manifest")

            fd, tmp_name = tempfile.mkstemp(prefix=f".{output.name}.", suffix=".tmp", dir=output.parent)
            os.close(fd)
            with zipfile.ZipFile(tmp_name, "w") as zout:
                zout.comment = zin.comment
                for item in zin.infolist():
                    payload = modified if item.filename == patch["entry"] else zin.read(item)
                    zout.writestr(item, payload)

        with zipfile.ZipFile(tmp_name, "r") as check:
            if sha256(entry_bytes(check, patch["entry"])) != expected_result:
                fail("post-write resource verification failed")
            if sha256(entry_bytes(check, manifest["mainExecutablePath"])) != manifest["mainExecutableSha256"]:
                fail("post-write engine verification failed")
            bad = check.testzip()
            if bad:
                fail(f"post-write ZIP integrity check failed at {bad}")

        os.replace(tmp_name, output)
        tmp_name = None
        print(json.dumps({
            "mode": args.mode,
            "patchId": patch["id"],
            "input": str(source),
            "inputSha256": source_hash,
            "output": str(output),
            "outputSha256": sha256(output.read_bytes()),
            "resource": patch["entry"],
            "resourceSha256": expected_result,
            "mainExecutableSha256": manifest["mainExecutableSha256"],
            "signatureStatus": "INVALIDATED; a macOS signing step is required",
        }, indent=2))
        return 0
    except (OSError, zipfile.BadZipFile, KeyError) as exc:
        fail(str(exc))
    finally:
        if tmp_name and os.path.exists(tmp_name):
            os.unlink(tmp_name)


if __name__ == "__main__":
    raise SystemExit(main())
