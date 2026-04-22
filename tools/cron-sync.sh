#!/usr/bin/env python3
"""
cron-sync.sh — Sync crontab from cron-registry.md (additive mode).

Reads ~/cron-registry.md, extracts the Entries table, checks which entries
are missing from the current crontab, and reports (or applies) any additions.

Strategy: ADDITIVE ONLY. Existing crontab lines are never touched — only
missing entries are added. This avoids reformatting the existing crontab.

Usage:
  cron-sync.sh          — dry run: show what would be added
  cron-sync.sh --apply  — apply: add missing entries to crontab

Never edit crontab directly. Edit ~/cron-registry.md instead, then run this.
"""

import sys
import os
import re
import subprocess
import tempfile

REGISTRY = os.path.expanduser("~/cron-registry.md")


def read_registry() -> list[dict]:
    """
    Parse the Entries table from cron-registry.md.
    Returns list of dicts with: schedule, command, purpose, log, skill.
    """
    with open(REGISTRY) as f:
        content = f.read()

    entries = []
    in_entries_table = False

    for line in content.splitlines():
        stripped = line.rstrip()

        if stripped.startswith("## Entries"):
            in_entries_table = True
            continue
        if in_entries_table and stripped.startswith("## "):
            break
        if not in_entries_table:
            continue
        if not stripped.startswith("|"):
            continue
        if re.match(r"^\|[-| ]+\|$", stripped):
            continue
        if "Schedule" in stripped and "Script" in stripped:
            continue  # header row

        cols = [c.strip() for c in stripped.strip("|").split("|")]
        if len(cols) < 2:
            continue

        schedule = cols[0].strip("`").strip()
        command = cols[1].strip().strip("`") if len(cols) > 1 else ""
        purpose = cols[2].strip() if len(cols) > 2 else ""
        log_path = cols[3].strip() if len(cols) > 3 else ""
        skill = cols[4].strip() if len(cols) > 4 else ""

        if not schedule or not command:
            continue

        entries.append({
            "schedule": schedule,
            "command": command,
            "purpose": purpose,
            "log": log_path,
            "skill": skill,
        })

    return entries


def entry_to_cron_line(entry: dict) -> str:
    """
    Convert a registry entry to a crontab line.
    If log_path is a real file path (not a note in parens), append redirection.
    """
    schedule = entry["schedule"]
    command = entry["command"]
    log_path = entry["log"]

    if log_path and not log_path.startswith("(") and log_path.strip():
        log_path = log_path.strip("`")
        line = f"{schedule} {command} >> {log_path} 2>&1"
    else:
        line = f"{schedule} {command}"

    return line


def get_current_crontab() -> str:
    result = subprocess.run(["crontab", "-l"], capture_output=True, text=True)
    if result.returncode != 0:
        return ""
    return result.stdout


def entry_is_present(crontab: str, entry: dict) -> bool:
    """
    Check if a registry entry is already in the crontab.
    Match on: schedule AND a significant portion of the command.
    """
    schedule = entry["schedule"]
    cmd_key = entry["command"][:60].replace("`", "")

    for line in crontab.splitlines():
        line = line.strip()
        if line.startswith("#"):
            continue
        if schedule in line and cmd_key in line:
            return True

    return False


def check_status(entries: list[dict], crontab: str) -> tuple[list, list]:
    """Returns (present_entries, missing_entries)."""
    present = []
    missing = []
    for entry in entries:
        if entry_is_present(crontab, entry):
            present.append(entry)
        else:
            missing.append(entry)
    return present, missing


def main():
    apply_mode = "--apply" in sys.argv

    if not os.path.isfile(REGISTRY):
        print(f"ERROR: registry not found at {REGISTRY}", file=sys.stderr)
        print("Create ~/cron-registry.md first. See cron-registry.md in claude-agent-os for the format.", file=sys.stderr)
        sys.exit(1)

    print(f"Reading registry: {REGISTRY}")
    entries = read_registry()
    print(f"Found {len(entries)} entries in registry.")

    current = get_current_crontab()
    present, missing = check_status(entries, current)

    print(f"\nStatus: {len(present)} present, {len(missing)} missing from crontab.")

    if present:
        print("\nPresent (already in crontab):")
        for e in present:
            print(f"  [OK] {e['schedule']}  {e['purpose'] or e['command'][:60]}")

    if missing:
        print("\nMissing (not in crontab):")
        for e in missing:
            cron_line = entry_to_cron_line(e)
            print(f"  [+] {cron_line}")

    if not missing:
        print("\nNo drift — all registry entries are present in crontab.")
        sys.exit(0)

    if apply_mode:
        print(f"\nApplying: adding {len(missing)} missing entries...")

        new_lines = [current.rstrip()]
        new_lines.append("")
        new_lines.append("# Added by cron-sync.sh:")
        for entry in missing:
            if entry["purpose"]:
                new_lines.append(f"# {entry['purpose']}")
            new_lines.append(entry_to_cron_line(entry))

        new_crontab = "\n".join(new_lines) + "\n"

        with tempfile.NamedTemporaryFile(mode="w", suffix=".crontab", delete=False) as f:
            f.write(new_crontab)
            tmp_path = f.name

        try:
            result = subprocess.run(["crontab", tmp_path], capture_output=True, text=True)
            if result.returncode != 0:
                print(f"ERROR: crontab write failed: {result.stderr}", file=sys.stderr)
                sys.exit(1)
            print("Crontab updated successfully.")
        finally:
            os.unlink(tmp_path)

        # Verify
        verify_crontab = get_current_crontab()
        _, still_missing = check_status(entries, verify_crontab)
        if still_missing:
            print(f"WARNING: {len(still_missing)} entries still missing after apply!")
        else:
            print(f"Verified: all {len(entries)} registry entries now present.")
    else:
        print(f"\nDry run — run with --apply to add {len(missing)} missing entries.")
        print("Tip: python3 ~/tools/cron-sync.sh --apply")


if __name__ == "__main__":
    main()
