#!/usr/bin/env python3
"""Compares the code with an older version, and names what bosses, plugins or servers could miss.

It fails when something is gone or different that was there before:
- natives, forwards and constants in include/, and what the code registers for them
- server settings (ff2_...), their defaults and the lowest and highest value
- commands
- abilities, their settings, and the plugin they are in
- the value that an ability uses when a boss leaves a setting out
- phrases for players

It also fails when the code uses a phrase that no translation has. A changed text for players is only a
warning, because a person has to write those: see "Texts that players read" in CONTRIBUTING.md.

Did you change something on purpose, and is that in the pull request under "Old bosses"? Then put the line
that this script prints in tools/on_purpose.txt, with the reason behind a #.

Usage: python3 tools/check_changes.py [BASE]     BASE is a branch or commit, origin/main when left out
"""
import json
import os
import re
import subprocess
import sys
import tempfile
from collections import Counter, defaultdict
from pathlib import Path

from check_parts import STRING, arguments, closing, strip_comments

ROOT = Path(__file__).resolve().parent.parent
ON_PURPOSE = ROOT / "tools/on_purpose.txt"
SOURCE = Path("addons/sourcemod/scripting")
PHRASES = Path("addons/sourcemod/translations")

NATIVE = re.compile(r"^[ \t]*(?:public\s+)?(native|forward)\s+([^;]+);", re.M)
METHODMAP = re.compile(r"^methodmap\s+(\w+)[^{]*\{(.*?)^\}", re.M | re.S)
ENUM = re.compile(r"^enum\b[^{;]*\{(.*?)\}", re.M | re.S)
DEFINE = re.compile(r"^#define[ \t]+(\w+)[ \t]+(.+?)[ \t]*$", re.M)
GETTER = re.compile(r"\.Get(Int|Float|Bool|String)\(")
# Phrases that come with SourceMod, in core.phrases.txt and common.phrases.txt
SOURCEMOD = {"No Access", "Command is in-game only", "Back", "Exit", "Next", "Previous", "Yes", "No", "Player no longer available"}


def calls(code, name):
    """What is between the brackets of every call of a function."""
    for match in re.finditer(rf"\b{name}\(", code):
        yield arguments(code[match.end():closing(code, match.end()) - 1])


def text(argument):
    match = re.fullmatch(STRING, argument.strip())
    return match.group(1) if match else None


def number(value):
    """1, 1.0 and "1" are the same default."""
    try:
        return f"{float(value.strip().strip(chr(34))):g}"
    except ValueError:
        return " ".join(value.split())


def signature(declaration):
    """A native without the names of its parameters, because only the types matter to a plugin."""
    declaration = " ".join(declaration.split())
    match = re.match(r"(.*?)([\w.]+)\s*\((.*)\)", declaration)
    if not match:
        return declaration, declaration
    kinds = []
    for p in arguments(match[3]):
        if p:
            before, _, default = p.partition("=")
            kinds.append(re.sub(r"\b\w+(?=\s*(\[[^\]]*\]\s*)*$)", "", before).replace(" ", "") + ("=" + default.strip() if default else ""))
    return match[2], f"{match[1].strip()}({', '.join(kinds)})"


def phrases(path):
    """Every phrase with its texts by language. A file is "Phrase" { "en" "text" }."""
    found, name = {}, None
    data = path.read_bytes()
    lines = data.decode("utf-16" if data[:2] in (b"\xff\xfe", b"\xfe\xff") else "utf-8-sig", "replace").splitlines()
    for i, line in enumerate(lines):
        words = re.findall(STRING, line)
        if len(words) == 1:
            name = words[0]
        elif len(words) >= 2 and name not in (None, "Phrases"):
            found.setdefault(name, {})[words[0]] = words[1]
    return found


def read(root):
    """Everything that others can count on: {kind: {name: value}}."""
    found = defaultdict(dict)
    defaults = defaultdict(Counter)
    used = {}
    for path in sorted((root / SOURCE).rglob("*")):
        if path.suffix not in (".sp", ".inc"):
            continue
        code = strip_comments(path.read_text(encoding="utf-8-sig", errors="replace").replace("\r", ""))
        name = path.relative_to(root / SOURCE).as_posix()
        if path.parent.name == "include":
            maps = [(m[1] + ".", m[2]) for m in METHODMAP.finditer(code)]
            for start, body in [("", METHODMAP.sub("", code))] + maps:
                for kind, declaration in NATIVE.findall(body):
                    what, how = signature(declaration)
                    found[kind][start + what] = how
                for what in re.findall(r"^[ \t]*property\s+\w+\s+(\w+)", body, re.M) + re.findall(r"^[ \t]*public\s+(?!native)(?:[\w\[\]]+\s+)*(\w+)\s*\(", body, re.M) * bool(start):
                    found["member"][start + what] = ""
            for body in ENUM.findall(code):
                last, step = None, -1
                for entry in arguments(body):
                    what, _, value = entry.partition("=")
                    if not (what := what.split(":")[-1].strip()):
                        continue
                    last, step = (" ".join(value.split()), 0) if value else (last, step + 1)
                    found["constant"][what] = f"{last or 0} + {step}" if step else last or "0"
            for what, value in DEFINE.findall(code):
                found["constant"][what] = value
        for call in calls(code, "CreateNative"):
            found["registered native"][text(call[0]) or call[0]] = ""
        for call in [*calls(code, "GlobalForward"), *calls(code, "CreateGlobalForward")]:
            found["registered forward"][text(call[0]) or call[0]] = ", ".join(call[1:])
        for call in calls(code, "CreateConVar"):
            limits = [number(c) for c in call[4:8]] + [""] * 4
            bounds = "".join(f", {word} {limits[i + 1]}" for i, word in ((0, "lowest"), (2, "highest")) if limits[i] == "true")
            found["server setting"][text(call[0]) or call[0]] = f"default {number(call[1]) or '(blank)'}{bounds}"
        for how in ("RegConsoleCmd", "RegAdminCmd", "RegServerCmd"):
            for call in calls(code, how):
                found["command"][text(call[0]) or call[0]] = how + (f" {call[2]}" if how == "RegAdminCmd" else "")
        for match in GETTER.finditer(code):
            call = arguments(code[match.end():closing(code, match.end()) - 1])
            at = 3 if match[1] == "String" else 1
            if (key := text(call[0])) and match[1] != "String":
                defaults[name, key][number(call[1]) if len(call) > at else "0"] += 1
            elif key and len(call) > at:
                defaults[name, key][" ".join(call[at].split()) or "(blank)"] += 1
        for match in re.finditer(rf"{STRING}\s*,\s*{STRING}", code):
            first = re.search(r"%[^%]", match[1])
            if first and first.group() in ("%t", "%T"):
                used.setdefault(match[2], name)

    for (name, key), values in defaults.items():
        found["default"][f'"{key}" in {name}'] = values
    for part in json.loads((root / "docs/parts.json").read_text(encoding="utf-8"))["parts"]:
        found["ability"][part["name"]] = f'in {part["plugin"]}'

        def settings(those, start):
            for s in those:
                found["setting"][f'"{start}{s["name"]}" of {part["name"]}'] = ""
                settings(s.get("settings", []), f'{start}{s["name"]}.')
        settings(part["settings"], "")
    for path in sorted((root / PHRASES).rglob("*.txt")):
        language = path.parent.name if path.parent.name != "translations" else ""
        for name, texts in phrases(path).items():
            for short, value in texts.items():
                if short != "#format" or not language:
                    found["phrase"][f'"{name}" ({short})'] = value
    return found, used


def compare(before, now):
    """Yields every difference that could break something."""
    for kind, old in before.items():
        for name, was in old.items():
            what = f"{kind} {name}"
            if name not in now[kind]:
                if kind != "default":  # The list of settings has those
                    yield f"{what} is gone"
            elif kind == "default":
                # Code can move, but then another place reads the same setting with the same value
                lost = was - now[kind][name]
                if lost and now[kind][name] - was:
                    yield f"{what} was {', '.join(sorted(lost))}, and now {', '.join(sorted(now[kind][name] - was))}"
            elif kind not in ("phrase",) and was != now[kind][name]:
                # A new parameter at the end that can be left out is fine
                if kind == "native" and now[kind][name].startswith(was[:-1]) and all("=" in p for p in now[kind][name][len(was) - 1:-1].strip(", ").split(", ")):
                    continue
                yield f"{what} was {was or 'nothing'}, and now {now[kind][name] or 'nothing'}"


def main():
    base = sys.argv[1] if len(sys.argv) > 1 else "origin/main"
    with tempfile.TemporaryDirectory() as folder:
        git = subprocess.run(["git", "archive", base, str(SOURCE), str(PHRASES), "docs/parts.json"], cwd=ROOT, capture_output=True)
        if git.returncode:
            sys.exit(git.stderr.decode())
        subprocess.run(["tar", "-x", "-C", folder], input=git.stdout, check=True)
        before, _ = read(Path(folder))
    now, used = read(ROOT)

    allowed = {re.split(r"(?:^|\s)#\s", line)[0].strip() for line in ON_PURPOSE.read_text(encoding="utf-8").splitlines()} if ON_PURPOSE.exists() else set()
    found = [line for line in compare(before, now) if line not in allowed]
    missing = sorted(name for name in used if f'"{name}" (en)' not in now["phrase"] and name not in SOURCEMOD)
    for name in missing:
        print(f'{used[name]} shows the phrase "{name}", but {PHRASES}/ doesn\'t have it')

    github = os.environ.get("GITHUB_ACTIONS")
    texts = [f"phrase {name} {'is new' if name not in before['phrase'] else 'changed'}" for name, value in now["phrase"].items() if before["phrase"].get(name) != value]
    for line in texts:
        print(f"{'::warning title=Text for players::' if github else 'Look at this: '}{line}. Did a person write it?")

    for line in found:
        print(line)
    if missing or found:
        sys.exit(f'\n{len(missing) + len(found)} problems. Old bosses, plugins and servers can count on these, see "Old bosses" in CONTRIBUTING.md.\n'
                 "Is one on purpose? Then put its line in tools/on_purpose.txt, with the reason behind a #")
    print(f"Nothing is gone that {base} has: " + ", ".join(f"{len(v)} {k}s" for k, v in now.items() if v))


if __name__ == "__main__":
    main()
