#!/usr/bin/env python3
"""Patch-layer guard: every upstream Swift file that references fork code must be registered.

Fork-owned files/modules have "Mashallah" in their path and are free. Any OTHER tracked
.swift file whose text mentions "Mashallah" (any case) is a hook into upstream code: it must be listed
in tools/hook-registry.txt (one path per line). Fails when
  - an unregistered file starts referencing the fork (a new, undocumented hook), or
  - a registered file no longer references it (stale line: the hook was removed or lost
    in an upstream merge - exactly the case an upstream sync must not hide).
`--write` regenerates the registry from the tree.
"""
import subprocess, sys

REGISTRY = "tools/hook-registry.txt"

def current():
    out = subprocess.run(["git", "grep", "-l", "-I", "-i", "Mashallah", "--", "*.swift"],
                         capture_output=True, text=True).stdout.split()
    return sorted(f for f in out if "mashallah" not in f.lower())

def main():
    now = current()
    if "--write" in sys.argv:
        open(REGISTRY, "w").write("\n".join(now) + "\n")
        print(f"wrote {len(now)} hooks to {REGISTRY}")
        return 0
    reg = sorted(l.strip() for l in open(REGISTRY) if l.strip() and not l.startswith("#"))
    new = sorted(set(now) - set(reg))
    gone = sorted(set(reg) - set(now))
    for f in new:
        print(f"UNREGISTERED hook: {f}  (add to {REGISTRY}: python3 tools/check-hooks.py --write)")
    for f in gone:
        print(f"STALE hook (no longer references the fork): {f}")
    if new or gone:
        return 1
    print(f"hook registry OK: {len(now)} upstream files carry fork hooks")
    return 0

sys.exit(main())
