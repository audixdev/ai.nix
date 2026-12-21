#!/usr/bin/env python3
"""Update hashes.json to the newest Claude Desktop in Anthropic's APT index.

Run from the repository root:  python3 packages/claude-desktop/update.py  (or: nix run .#update-claude-desktop)
"""

import base64
import json
import sys
import urllib.request
from pathlib import Path

APT_BASE = "https://downloads.claude.ai/claude-desktop/apt/stable"

# Nix system -> Debian architecture.
ARCHITECTURES = {
    "x86_64-linux": "amd64",
    "aarch64-linux": "arm64",
}


def parse_version(version: str) -> tuple[int, ...]:
    return tuple(int(part) for part in version.split("."))


def releases(debian_arch: str) -> dict[str, dict[str, str]]:
    """Return every claude-desktop entry in one architecture's Packages index, by version."""
    url = f"{APT_BASE}/dists/stable/main/binary-{debian_arch}/Packages"
    with urllib.request.urlopen(url, timeout=60) as response:
        index = response.read().decode()

    found = {}
    # One stanza per published version, separated by blank lines.
    for stanza in index.split("\n\n"):
        fields = dict(
            line.split(": ", 1) for line in stanza.splitlines() if ": " in line
        )
        if fields.get("Package") == "claude-desktop":
            found[fields["Version"]] = fields

    if not found:
        sys.exit(f"No claude-desktop package found in {url}")

    return found


def source(fields: dict[str, str]) -> dict[str, str]:
    digest = base64.b64encode(bytes.fromhex(fields["SHA256"])).decode()
    return {
        "url": f"{APT_BASE}/{fields['Filename']}",
        "hash": f"sha256-{digest}",
    }


def main() -> None:
    # The working directory, not __file__: under `nix run` this script lives in
    # the read-only Nix store.
    hashes_file = Path("packages/claude-desktop/hashes.json")
    if not hashes_file.exists():
        sys.exit("packages/claude-desktop/hashes.json not found. Run this from the repository root.")

    current = json.loads(hashes_file.read_text())
    indexes = {system: releases(arch) for system, arch in ARCHITECTURES.items()}

    # All systems share one version, so pick the newest one published for every
    # architecture. If one architecture is ahead, wait for the others.
    common = set.intersection(*(set(index) for index in indexes.values()))
    if not common:
        sys.exit("No claude-desktop version is published for every architecture.")
    version = max(common, key=parse_version)

    for system, index in indexes.items():
        newest = max(index, key=parse_version)
        if newest != version:
            print(f"{system} already has {newest}; waiting for the other architectures.")

    if parse_version(version) < parse_version(current["version"]):
        print(f"Index has {version}, older than {current['version']}. Not downgrading.")
        return

    new = {
        "version": version,
        "sources": {system: source(index[version]) for system, index in indexes.items()},
    }

    if new == current:
        print(f"Already up to date ({version}).")
        return

    hashes_file.write_text(json.dumps(new, indent=2) + "\n")
    if version == current["version"]:
        print(f"Updated sources for {version}.")
    else:
        print(f"Updated {current['version']} -> {version}.")


if __name__ == "__main__":
    main()
