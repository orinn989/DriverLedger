#!/usr/bin/env python3
"""Package an actual unsigned iPhoneOS archive for local re-signing, never Simulator apps."""

import argparse
import hashlib
import json
import plistlib
import zipfile
from pathlib import Path


def package(app: Path, output: Path) -> dict:
    app = app.resolve(strict=True)
    info = plistlib.loads((app / "Info.plist").read_bytes())
    if app.suffix != ".app" or "iPhoneOS" not in info.get("CFBundleSupportedPlatforms", []):
        raise ValueError("An iPhoneOS .app archive is required; Simulator builds cannot be installed.")
    if info.get("MinimumOSVersion") != "17.0":
        raise ValueError("The device archive must preserve the iOS 17.0 deployment target.")
    executable = app / info["CFBundleExecutable"]
    if not executable.is_file():
        raise ValueError("The archive has no application executable.")
    if (app / "embedded.mobileprovision").exists() or (app / "_CodeSignature").exists():
        raise ValueError("Expected an unsigned archive without a provisioning profile or signature.")
    if info.get("DriveLedgerCloudKitContainerIdentifier"):
        raise ValueError("The personal sideload build must keep CloudKit disabled.")
    output = output.resolve()
    output.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(output, "w", compression=zipfile.ZIP_DEFLATED) as archive:
        for file in sorted(app.rglob("*")):
            if file.is_symlink():
                raise ValueError("Unexpected symbolic link in the iPhone application bundle.")
            if file.is_file():
                archive.write(file, (Path("Payload") / app.name / file.relative_to(app)).as_posix())
    with zipfile.ZipFile(output) as archive:
        bad = archive.testzip()
        if bad:
            raise ValueError(f"Corrupt IPA entry: {bad}")
    hasher = hashlib.sha256()
    with output.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1_024 * 1_024), b""):
            hasher.update(chunk)
    digest = hasher.hexdigest()
    metadata = {
        "file": output.name,
        "bundleIdentifier": info["CFBundleIdentifier"],
        "version": info["CFBundleShortVersionString"],
        "build": info["CFBundleVersion"],
        "minimumIOS": info["MinimumOSVersion"],
        "platform": "iPhoneOS",
        "signed": False,
        "cloudKitConfigured": False,
        "sha256": digest,
    }
    output.with_suffix(".json").write_text(json.dumps(metadata, indent=2) + "\n", encoding="utf-8")
    output.with_suffix(".sha256").write_text(f"{digest}  {output.name}\n", encoding="utf-8")
    return metadata


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("app", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    print(json.dumps(package(args.app, args.output), indent=2))
