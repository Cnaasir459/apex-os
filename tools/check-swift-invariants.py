#!/usr/bin/env python3
"""Static invariants for the APEX-OS Swift GET/SETUP/READY and online work.

This complements the macOS swiftc typecheck; it cannot verify runtime
behavior on an iPhone. Run from the repository root.
"""
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parent.parent
failures = []


def read(rel):
    path = ROOT / rel
    if not path.is_file():
        failures.append(f"missing file: {rel}")
        return ""
    return path.read_text(encoding="utf-8")


def require(rel, needles):
    text = read(rel)
    for needle in needles:
        if needle not in text:
            failures.append(f"{rel}: missing {needle!r}")


def forbid(rel, needles):
    text = read(rel)
    lowered = text.lower()
    for needle in needles:
        if needle.lower() in lowered:
            failures.append(f"{rel}: forbidden {needle!r}")


require("ios/GameFiles.swift", [
    "https://dropdrive.rip/d/zGXipg51",
    "19_908_380_705",
    "WKDownloadDelegate",
    "WKDownload",
    "resumeDownload(fromResumeData:",
    "decideDestinationUsing",
    "case rar5",
    "case zip",
    "discardPartialDownload",
    "hasResumeData",
    "volumeAvailableCapacityForImportantUsageKey",
    "RAR5 archive named mirror.zip",
    "Never overwrite",
    "DropDriveBrowserSheet",
])

forbid("ios/GameFiles.swift", [
    "X-Amz-Signature",
    "cloudflarestorage.com",
    "?token=",
    "dropdrive-rip-token",
    "Bearer ",
    "NSAllowsArbitraryLoads",
])

require("ios/Launcher.swift", [
    "STAGE 1 • GET",
    "STAGE 2 • SETUP",
    "STAGE 3 • READY",
    "DOWNLOAD FROM DROPDRIVE",
    "Getting your game files... Downloading and unpacking.",
    "SHARE THE GAME FILES",
    "Sharing disabled",
    "DropDriveBrowserSheet(store: dropDrive)",
    "isOn: .constant(false)",
    "GameArchiveInspector.kind(of: localURL)",
    "roomBrowserCard(",
    "refreshRooms()",
    "YOUR ROOM",
])

forbid("ios/Launcher.swift", [
    "Five Star Port",
    "fivestarport",
])

require("ios/OnlineClient.swift", [
    "import Security",
    "SecItemCopyMatching",
    "kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly",
    "https://apex-online-server.onrender.com",
    "auth/register",
    "auth/login",
    "auth/me",
    "auth/logout",
    "auth/device",
    "Bearer ",
    "online/session/create",
    "online/session/join",
    "online/sessions",
    "func listSessions(token: String? = nil)",
    "func refreshRooms() async",
    "func joinRoom(session: OnlineSession, password: String)",
    "case .http(401, _)",
    "case .http(let status, let message)",
    "lastModerationNotice",
    "func logout() async",
    "clearLocalSession()",
])

forbid("ios/OnlineClient.swift", [
    "X-Admin-Key",
    "ADMIN_API_KEY",
    "password_hash",
])

require("build.rs", ["ios/GameFiles.swift"])
require(".github/workflows/swift-client.yml", ["ios/GameFiles.swift", "tools/check-swift-invariants.py"])

if failures:
    print("Swift static invariant check FAILED:")
    for item in failures:
        print(" -", item)
    sys.exit(1)

print("Swift static invariant check passed.")
