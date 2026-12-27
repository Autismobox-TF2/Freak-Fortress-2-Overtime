#!/usr/bin/env python3
"""Checks the animations of the abilities that a change adds or edits.

Every ability is a card on the boss creator website, and every card has a small animation of what it does.
The animations are in the repository of the site. This compares docs/parts.json with an older commit:
- it fails when a new ability has no animation there
- it lists the abilities that changed, because their animation can be wrong now

"Documenting an ability" in CONTRIBUTING.md says what to do.

Usage: python3 tools/check_animations.py [commit to compare with, origin/main if left out]
"""
import json
import os
import subprocess
import sys
import urllib.error
import urllib.request

import list_parts

SITE = "https://raw.githubusercontent.com/Autismobox-TF2/FF2-Boss-Creator/main/"
HOW = "https://github.com/Autismobox-TF2/FF2-Boss-Creator/blob/main/demos/README.md"
ERROR = "::error::" if "GITHUB_ACTIONS" in os.environ else ""


def fetch(path):
    """A list from the site, or None if the site doesn't have it."""
    try:
        with urllib.request.urlopen(SITE + path, timeout=30) as answer:
            return json.load(answer)
    except urllib.error.HTTPError as error:
        if error.code == 404:
            return None
        sys.exit(f"{ERROR}The boss creator website answered with error {error.code}. Run this check again later")
    except (OSError, ValueError):
        sys.exit(f"{ERROR}Couldn't reach the boss creator website on GitHub. Run this check again later")


def abilities(text):
    return {(part["plugin"], part["name"]): part for part in json.loads(text)["parts"]}


def compare(before, now, animated, hidden=()):
    """The new abilities without an animation, and the changed abilities that have one."""
    have = {name.split(":")[0] for name in animated}
    names = {name for _, name in before}
    missing, changed = [], []
    for (plugin, name), part in sorted(now.items()):
        old = before.get((plugin, name))
        if name not in names:
            if name not in have and f"{plugin}/{name}" not in hidden:
                missing.append(name)
        # An ability that only moved to another plugin still does the same
        elif old and old != part and name in have:
            changed.append(name)
    return missing, changed


def main():
    base = sys.argv[1] if len(sys.argv) > 1 else "origin/main"
    root = list_parts.ROOT
    before = subprocess.run(["git", "show", f"{base}:docs/parts.json"], cwd=root, capture_output=True, text=True, check=True).stdout
    before, now = abilities(before), abilities((root / "docs/parts.json").read_text(encoding="utf-8"))
    # Without a new or changed ability, the site doesn't matter
    if all(before.get(key) == part for key, part in now.items()):
        print("No ability is new or changed")
        return
    animated = fetch("demos/index.json")
    if animated is None:
        print("The site has no animations yet, so there is nothing to check")
        return
    looks = fetch("data/block-looks.json") or {}
    missing, changed = compare(before, now, animated, looks.get("hidden", ()))

    for name in changed:
        print(f'{"::warning::" if ERROR else ""}"{name}" changed. Watch its animation on the site, and change it if it\'s wrong. See {HOW}')
    for name in missing:
        print(f'{ERROR}"{name}" is new and has no animation. Add one to the site first. See {HOW}')
    if missing:
        sys.exit(1)
    print("Every new ability has an animation")


if __name__ == "__main__":
    main()
