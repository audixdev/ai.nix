#!/usr/bin/env python3
"""Write the title and notes for a combined ai.nix release.

Usage: release_notes.py PREVIOUS_VERSIONS_JSON NOTES_OUT TITLE_OUT

Run from the repository root. PREVIOUS_VERSIONS_JSON is the versions map hidden
in the latest release's notes ("" when there is no release yet). Exits 0 and
writes both files when a release is due: when any app differs from that
release. Exits 1 when nothing changed, so the caller skips the release.
"""

import json
import sys
from pathlib import Path

# App -> (display name, command).
APPS = {
    "claude-desktop": ("Claude Desktop", "claude-desktop"),
    "codex-desktop": ("ChatGPT / Codex Desktop", "codex-desktop"),
}

MARKER = "ai-nix-versions"


def main() -> None:
    previous_json, notes_out, title_out = sys.argv[1:4]
    previous = json.loads(previous_json) if previous_json.strip() else {}

    current = {
        app: json.loads(Path(f"packages/{app}/hashes.json").read_text())["version"]
        for app in APPS
    }
    updated = [app for app in APPS if current[app] != previous.get(app)]
    if not updated:
        print("No app changed since the latest release.")
        sys.exit(1)

    # The title names what this release ships new.
    title = ", ".join(f"{APPS[app][0]} {current[app]}" for app in updated)

    rows = []
    for app, (name, command) in APPS.items():
        if app in updated:
            old = previous.get(app)
            status = f"**new** (was {old})" if old else "**new**"
        else:
            status = "unchanged"
        rows.append(f"| {name} | `{command}` | {current[app]} | {status} |")

    notes = "\n".join(
        [
            "## Apps in this release",
            "",
            "| App | Command | Version | |",
            "|---|---|---|---|",
            *rows,
            "",
            "Update with `nix flake update ai-nix`, then rebuild your system.",
            "",
            # Read back by the next run to see what changed.
            f"<!-- {MARKER}: {json.dumps(current, separators=(',', ':'))} -->",
        ]
    )

    Path(notes_out).write_text(notes + "\n")
    Path(title_out).write_text(title + "\n")
    print(f"Release due: {title}")


if __name__ == "__main__":
    main()
