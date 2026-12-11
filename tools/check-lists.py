#!/usr/bin/env python3
"""Check the package lists against the UAD-ng list.

Usage:
    curl -fsSL -o /tmp/uad_lists.json \
      https://raw.githubusercontent.com/Universal-Debloater-Alliance/universal-android-debloater-next-generation/main/resources/assets/uad_lists.json
    python3 tools/check-lists.py /tmp/uad_lists.json

Fails (exit 1) if:
  - a remove-*.txt or freeze.txt package is rated Expert or Unsafe by UAD-ng;
  - a package appears in two lists;
  - a "[UAD: X]" label in a list no longer matches UAD-ng's rating.
"""
import json
import re
import sys
from pathlib import Path

LISTS = Path(__file__).resolve().parent.parent / "lists"
ACTION_LISTS = ["remove-safe.txt", "remove-google.txt", "remove-features.txt", "freeze.txt"]
ALL_LISTS = ACTION_LISTS + ["never-touch.txt", "keep.txt"]


def read(name):
    out = []
    for line in (LISTS / name).read_text().splitlines():
        body = line.split("#", 1)[0].strip()
        if not body:
            continue
        label = re.search(r"\[UAD: (\w+)\]", line)
        out.append((body.split()[0], label.group(1) if label else None))
    return out


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    uad = json.loads(Path(sys.argv[1]).read_text())
    problems = []
    seen = {}
    for name in ALL_LISTS:
        for pkg, label in read(name):
            if pkg in seen:
                problems.append(f"{pkg}: in both {seen[pkg]} and {name}")
            seen[pkg] = name
            rating = uad.get(pkg, {}).get("removal")
            if name in ACTION_LISTS and rating in ("Expert", "Unsafe"):
                problems.append(f"{pkg}: UAD-ng says {rating}, but it is in {name}")
            if label and rating and label != rating:
                problems.append(f"{pkg}: {name} says [UAD: {label}], UAD-ng now says {rating}")
    total = sum(len(read(n)) for n in ALL_LISTS)
    for p in problems:
        print("PROBLEM:", p)
    print(f"checked {total} packages in {len(ALL_LISTS)} lists: {len(problems)} problem(s)")
    sys.exit(1 if problems else 0)


if __name__ == "__main__":
    main()
