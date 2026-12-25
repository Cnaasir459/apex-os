Warning: fs was declared with const; use let for reassignable variables.
#!/usr/bin/env python3
"""Verify signing changed only the embedded Mach-O code-signature region."""

from __future__ import annotations

import argparse
import hashlib
import struct
from pathlib import Path


LC_CODE_SIGNATURE = 0x1D
ARM64 = 0x0100000C


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def signature_region(data: bytes, label: str) -> tuple[int, int, int]:
    if len(data) < 32 or data[:4] != b"\xcf\xfa\xed\xfe":
        raise SystemExit(f"{label}: expected a 64-bit little-endian Mach-O")
    cpu = struct.unpack_from("<I", data, 4)[0]
    if cpu != ARM64:
        raise SystemExit(f"{label}: unexpected CPU type 0x{cpu:08x}")
    ncmds = struct.unpack_from("<I", data, 16)[0]
    cursor = 32
    found = None
    for _ in range(ncmds):
        if cursor + 8 > len(data):
            raise SystemExit(f"{label}: truncated load command")
        command, command_size = struct.unpack_from("<II", data, cursor)
        if command_size < 8 or cursor + command_size > len(data):
            raise SystemExit(f"{label}: invalid load command size")
        if command == LC_CODE_SIGNATURE:
            if command_size < 16 or found is not None:
                raise SystemExit(f"{label}: invalid or duplicate LC_CODE_SIGNATURE")
            data_offset, data_size = struct.unpack_from("<II", data, cursor + 8)
            found = (data_offset, data_size, cursor + 12)
        cursor += command_size
    if found is None:
        raise SystemExit(f"{label}: LC_CODE_SIGNATURE is missing")
    data_offset, data_size, size_field = found
    if data_offset < cursor or data_offset + data_size > len(data):
        raise SystemExit(f"{label}: signature region is out of bounds")
    return data_offset, data_size, size_field


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("baseline", type=Path, help="exact executable before re-signing")
    parser.add_argument("signed", type=Path, help="executable after re-signing")
    args = parser.parse_args()
    baseline = args.baseline.read_bytes()
    signed = args.signed.read_bytes()
    base_offset, base_size, base_size_field = signature_region(baseline, "baseline")
    signed_offset, signed_size, signed_size_field = signature_region(signed, "signed")
    if base_offset != signed_offset:
        raise SystemExit("code signature data offset changed")

    base_prefix = bytearray(baseline[:base_offset])
    signed_prefix = bytearray(signed[:signed_offset])
    base_prefix[base_size_field:base_size_field + 4] = b"\0\0\0\0"
    signed_prefix[signed_size_field:signed_size_field + 4] = b"\0\0\0\0"
    if base_prefix != signed_prefix:
        raise SystemExit("executable bytes or Mach-O load commands changed outside the signature size field")

    base_tail = baseline[base_offset + base_size:]
    signed_tail = signed[signed_offset + signed_size:]
    if base_tail != signed_tail:
        raise SystemExit("bytes after the code-signature region changed")

    print(
        "Mach-O preservation verified: all bytes outside the embedded code-signature blob "
        "and its LC_CODE_SIGNATURE size field are identical."
    )
    print(f"baseline_sha256={sha256(baseline)}")
    print(f"signed_sha256={sha256(signed)}")
    print(f"code_signature_offset={base_offset}")
    print(f"baseline_signature_size={base_size}")
    print(f"signed_signature_size={signed_size}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
