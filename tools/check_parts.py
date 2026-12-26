#!/usr/bin/env python3
"""Checks that every ability and setting is explained in the opening comment of its plugin.

It fails when:
- the code has an ability that no plugin lists, or a plugin lists one that isn't in its code
- the code reads a setting that isn't listed at the ability it belongs to
- an ability or setting has no description, or a very long one
- docs/parts.json is out of date

The code is read as text, so this can't follow everything. A setting counts for one ability when the
settings of that ability can be followed to where it is read. Otherwise it is enough when the opening
comment has it anywhere. The text above the first ability counts for all abilities of the plugin.
"Documenting an ability" in CONTRIBUTING.md says how to write a description.

Usage: python3 tools/check_parts.py
"""
import re
import subprocess
import sys

import list_parts

MAX_LENGTH = 200

STRING = r'"((?:[^"\\]|\\.)*)"'
FUNCTION = re.compile(r"^(?:[\w:\[\]]+[ \t]+)+(\w+)\(([^\n]*)\)[ \t]*\n\{\n(.*?)^\}", re.M | re.S)
INCLUDE = re.compile(r'^#include "([^"]+)"', re.M)
PARAMETER = re.compile(r"(\w+)(?:\[[^\]]*\])*\s*(?:=.*)?$")
DECLARED = re.compile(r"\b(?:ConfigData|AbilityData|ConfigMap)\s+(\w+)")
COMPARE = re.compile(rf"!StrContains\((\w+), {STRING}, false\)")
ABILITY = re.compile(r"(rage|special)_\w+")
SET = re.compile(rf"\.Set(?:Int|Float|Bool|String)\({STRING}")
EVENT = re.compile(
    r"(?P<if>\bif\()"
    r"|(?:\b(?P<to>\w+)\s*=(?!=)\s*(?:\w+\s*\?\s*)?)?\b(?P<on>\w+(?:\([^()]*\))?)\.Get(?P<kind>Ability|Section)\((?P<name>[^,()]*)"
    r"|\b(?P<config>\w+)\.Get(?:Int|Float|Bool|String|KeyValType|Size)\((?P<key>[^,()]*)"
    r"|(?:\b(?P<result>\w+)\s*=(?!=)\s*)?\b(?P<call>[A-Za-z_]\w*)\("
)


def strip_comments(text):
    """Removes comments, but not from texts that contain // such as links."""
    return re.sub(rf"{STRING}|//[^\n]*|/\*.*?\*/", lambda m: m.group() if m.group()[0] == '"' else "", text, flags=re.S)


def closing(text, start):
    """The position after the bracket that closes the one before start."""
    depth = 1
    for match in re.compile(r'"(?:[^"\\]|\\.)*"|\'(?:[^\'\\]|\\.)+\'|[(){}\[\]]').finditer(text, start):
        if match.group()[0] in "\"'":
            continue
        depth += 1 if match.group() in "({[" else -1
        if not depth:
            return match.end()
    return len(text)


def arguments(text):
    """Splits what is between the brackets of a call or a function."""
    parts, start = [], 0
    for match in re.compile(r'"(?:[^"\\]|\\.)*"|\'(?:[^\'\\]|\\.)+\'|[({\[]|,').finditer(text):
        if match.start() < start:
            continue
        if match.group() == ",":
            parts.append(text[start:match.start()].strip())
            start = match.end()
        elif match.group() in "({[":
            end = closing(text, match.end())
            if "," in text[match.end():end]:
                return parts + arguments(text[start:match.start()] + "_" + text[end:])
    return parts + [text[start:].strip()]


def read_code(path):
    return strip_comments(path.read_text(encoding="utf-8-sig").replace("\r", ""))


def included(path):
    """The files that a plugin includes from this repository, except include/."""
    files = (path.parent / name for name in INCLUDE.findall(read_code(path)))
    return {file for file in files if file.exists()}


class Plugin:
    """Finds the abilities and settings in the code of one plugin."""

    def __init__(self, path):
        code = read_code(path)
        # What the core includes too is about weapons and attributes, which aren't settings of an ability
        shared = included(path) - included(list_parts.SCRIPTS / "freak_fortress_2.sp")
        self.code = "\n".join([code] + [read_code(file) for file in sorted(shared)])
        self.functions = {}
        for name, parameters, body in FUNCTION.findall(self.code):
            names = [PARAMETER.search(p) for p in arguments(parameters)]
            self.functions[name] = ([n.group(1) if n else "" for n in names], parameters, body)
        self.remembered = set(SET.findall(self.code))
        self.abilities = set()
        self.settings = set()  # Pairs of an ability and a setting, None for an ability that isn't known
        self.seen = set()
        for name, _, _ in FUNCTION.findall(code):
            self.follow(name, {})

    def value(self, text, known):
        """The text or ability that an argument stands for, if known."""
        match = re.fullmatch(STRING, text)
        return match.group(1) if match else known.get(text)

    def follow(self, name, known):
        """Goes through a function. "known" has the text or ability behind its variables."""
        key = (name, tuple(sorted(known.items())))
        if key in self.seen:
            return
        self.seen.add(key)

        names, parameters, body = self.functions[name]
        configs = set(DECLARED.findall(parameters)) | set(DECLARED.findall(body))
        scopes, position = [], 0
        while match := EVENT.search(body, position):
            position = match.end()
            while scopes and match.start() >= scopes[-1][0]:
                known = scopes.pop()[1]

            if match["if"]:
                end = closing(body, position)
                compare = COMPARE.search(body, position, end)
                if compare and (ABILITY.match(compare[2]) or (name == "FF2R_OnAbility" and compare[1] in names)):
                    self.abilities.add(compare[2])
                    block = re.compile(r"\s*\{").match(body, end)
                    scopes.append((closing(body, block.end()) if block else body.find(";", end) + 1, known))
                    known = {**known, compare[1]: compare[2]}
                    if compare[1] in names:
                        known.update({c: compare[2] for c in configs if c in names})
            elif match["kind"]:
                value = self.value(match["name"].strip(), known)
                if match["kind"] == "Ability":
                    if match["name"].startswith('"'):
                        self.abilities.add(value)
                elif match["on"] in configs:
                    if value:
                        self.settings.add((known.get(match["on"]), value))
                    value = known.get(match["on"])
                if match["to"]:
                    known = {k: v for k, v in known.items() if k != match["to"]}
                    if value:
                        known[match["to"]] = value
            elif match["config"]:
                value = self.value(match["key"].strip(), known)
                if value and match["config"] in configs:
                    self.settings.add((known.get(match["config"]), value))
            elif match["call"] in self.functions:
                values = arguments(body[position:closing(body, position) - 1])
                values = {n: self.value(v, known) for n, v in zip(self.functions[match["call"]][0], values)}
                self.follow(match["call"], {n: v for n, v in values.items() if v and n})
                if match["result"] in configs:
                    ability = next((v for v in values.values() if v and ABILITY.match(v)), None)
                    known = {k: v for k, v in known.items() if k != match["result"]}
                    if ability:
                        known[match["result"]] = ability


def quoted(lines):
    """All names between quotes in some lines."""
    return {name for line in lines for name in re.findall(r'"([^"]*)"', line)}


def plain(setting):
    """"text_en" is "text" in a language, and "difficulty.tracker" is "tracker" in a section."""
    return re.sub(r"_en$", "", setting.split(".")[-1])


def walk(settings, path=()):
    for setting in settings:
        yield path, setting
        yield from walk(setting.get("settings", []), path + (setting["name"],))


def main():
    problems = []
    listed = {path: list_parts.read_plugin(path) for path in sorted(list_parts.SCRIPTS.glob("ff2r_*.sp"))}
    everywhere = {part["name"] for parts in listed.values() for part in parts}
    count = 0

    for path, parts in listed.items():
        plugin = Plugin(path)
        names = {part["name"]: {s["name"] for _, s in walk(part["settings"])} for part in parts}
        comment = list_parts.header(path)
        first = next((i for i, line in enumerate(comment) if list_parts.ENTRY.match(line)), len(comment))
        anywhere = quoted(comment)
        # Text above the first ability is about all of them. Lines of their own can explain old names
        for_all = quoted(comment[:first])
        notes = quoted(line for line in comment if line.startswith("//") and not list_parts.OPTION.match(line))
        read = {setting for _, setting in plugin.settings}

        def problem(text):
            problems.append(f"{path.name}: {text}")

        for ability in sorted(plugin.abilities - everywhere - notes):
            problem(f'"{ability}" is in the code, but not in the opening comment')
        for ability in sorted(set(names)):
            if f'"{ability}"' not in plugin.code:
                problem(f'"{ability}" is in the opening comment, but not in the code')

        for ability, setting in sorted(plugin.settings, key=lambda s: (s[0] or "", s[1])):
            if setting == "plugin_name" or setting in plugin.remembered or plain(setting) in for_all | notes:
                continue
            if ability in names:
                if plain(setting) not in names[ability]:
                    problem(f'"{ability}" reads "{setting}", but doesn\'t list it')
            elif ability is None and plain(setting) not in anywhere:
                problem(f'the code reads "{setting}", but the opening comment doesn\'t list it')

        for part in parts:
            count += 1
            described = {s["name"] for _, s in walk(part["settings"]) if s["description"]}
            texts = [(f'"{part["name"]}"', part["description"])]
            if not part["description"]:
                problem(f'"{part["name"]}" has no description')
            for section, setting in walk(part["settings"]):
                name = setting["name"]
                texts.append((f'"{name}" of "{part["name"]}"', setting["description"]))
                # Names in a section can be an example, unless the code knows them
                if name not in described and not name.isdigit() and (not section or name in read):
                    described.add(name)
                    problem(f'"{name}" of "{part["name"]}" has no description')
            for name, text in texts:
                if len(text) > MAX_LENGTH:
                    problem(f"the description of {name} has {len(text)} characters, more than {MAX_LENGTH}")

    if subprocess.run([sys.executable, list_parts.__file__, "--check"], capture_output=True).returncode:
        problems.append("docs/parts.json is out of date. Run: python3 tools/list_parts.py")

    for text in problems:
        print(text)
    if problems:
        sys.exit(f'{len(problems)} problems. See "Documenting an ability" in CONTRIBUTING.md')
    print(f"All {count} abilities and their settings are documented")


if __name__ == "__main__":
    main()
