#!/usr/bin/env python3
"""Checks the code for mistakes that compile fine and only show up on a server.

It fails when:
- OnPluginEnd of an ability plugin calls FF2R_GetBossData, which gives an error when Freak Fortress is already gone
- an ability plugin with parts.sp calls FF2R_DoBossSlot, which gives an error when the player is no boss anymore
- TF2_OnTakeDamage hurts somebody or starts a slot, which crashes a server with the plugin tf_ontakedamage
- a command that players can type doesn't look at who may use it
- the database can't read a query, or doesn't have the table or column in it. Players would lose what they chose

The code is read as text. Calls are followed from function to function, but not through timers, hooks and forwards.

Usage: python3 tools/check_code.py
"""
import re
import sqlite3
import sys

from check_parts import FUNCTION, STRING, included, read_code
from list_parts import SCRIPTS

CALL = re.compile(r"\b([A-Za-z_]\w*)\(")
COMMAND = re.compile(r"\b(?:RegFreakCmd|RegPlayerCmd)\((?:\"[^\"]*\", )+(\w+)")
DEFINE = re.compile(rf'^#define[ \t]+(\w+)[ \t]+{STRING}', re.M)
QUERY = re.compile(rf'"[A-Z]+ (?:[^"\\]|\\.)*"(?:\s*\.\.\.\s*(?:{STRING}|\w+))*')
HURTS = {"SDKHooks_TakeDamage", "ForcePlayerSuicide", "FF2R_DoBossSlot", "DoSlot", "DoSlots", "Bosses_UseSlot", "Bosses_UseSlotOn", "Bosses_UseAbility"}


# These know if Freak Fortress is still there, so what comes after them is fine
SAFE = {"Subplugin_GetBossData", "Subplugin_Enabled"}
# These do nothing when a plugin ends without Freak Fortress, because there are no settings to read then
NOT_AT_THE_END = {"EndHeadBomb", "DoSlots"}


def functions(files):
    """The code of every function by its name. Two files can have one with the same name"""
    found = {}
    for file in files:
        for name, _, body in FUNCTION.findall(read_code(file)):
            found.setdefault(name, []).append(body)
    return found


def find(code, start, wanted, stop=(), until=()):
    """How a function gets to one of the wanted calls, such as "OnPluginEnd > EndAll > FF2R_GetBossData"

    It doesn't follow the calls in stop, and not what comes after a call in until."""
    paths, seen = [[start]], {start}
    while paths:
        path = paths.pop(0)
        for body in code.get(path[-1], []):
            for call in CALL.findall(body):
                if call in wanted:
                    yield " > ".join(path + [call])
                elif call in until:
                    break
                elif call in code and call not in seen and call not in stop:
                    seen.add(call)
                    paths.append(path + [call])


def queries(files):
    """Runs every query of a plugin in an empty database, and gives the ones that fail"""
    found = []
    for file in files:
        code = read_code(file)
        names = dict(DEFINE.findall(code))
        for match in QUERY.finditer(code):
            text = "".join(part[1] if part[0].startswith('"') else names.get(part[0], part[0]) for part in re.findall(rf"({STRING}|\w+)", match.group()))
            # By the first word or one further on, so that a typo in one of them is found too
            if not re.match(r"(CREATE|INSERT|REPLACE|SELECT|UPDATE|DELETE|ALTER|DROP) ", text) and not re.search(r" (FROM|INTO|TABLE|SET|INDEX) ", text):
                continue
            found.append((not text.startswith("CREATE"), re.sub(r"%!?[dis]", "1", text), file))
    with sqlite3.connect(":memory:") as database:
        for _, text, file in sorted(found, key=lambda query: query[0]):  # The tables come first
            try:
                database.execute(text)
            except sqlite3.Error as error:
                yield f"{file.name}: the query \"{text}\" doesn't work: {error}"


def main():
    problems = []
    core = SCRIPTS / "freak_fortress_2.sp"
    plugins = sorted(SCRIPTS.glob("ff2r_*.sp"))

    for path in [core] + plugins:
        files = [path]
        for file in files:
            files += sorted(included(file) - set(files))
        code = functions(files)
        problems += queries(files)

        # The core waits with the slots in SDKHook_UseHitSlot
        for way in find(code, "TF2_OnTakeDamage", HURTS, stop={"SDKHook_UseHitSlot"}):
            problems.append(f"{path.name}: {way} crashes the server. Wait a frame, or use SDKHook_UseHitSlot in the core")
        if path == core:
            for file in files:
                for callback in COMMAND.findall(read_code(file)):
                    if not any(re.search(r"\b(CanUseCommand|Preference_CanToggle)\(", body) for body in code.get(callback, [])):
                        problems.append(f"{file.name}: the command of {callback} has to call CanUseCommand")
            continue

        for way in find(code, "OnPluginEnd", {"FF2R_GetBossData"}, stop=NOT_AT_THE_END, until=SAFE):
            problems.append(f"{path.name}: {way} gives an error when Freak Fortress is gone. Use Subplugin_GetBossData")
        if SCRIPTS / "freak_fortress_2/parts.sp" in files:
            for name, bodies in code.items():
                if name != "DoSlot" and any("FF2R_DoBossSlot(" in body for body in bodies):
                    problems.append(f"{path.name}: {name} has to use DoSlot or DoSlots instead of FF2R_DoBossSlot")

    for text in dict.fromkeys(problems):
        print(text)
    if problems:
        sys.exit(f"{len(dict.fromkeys(problems))} problems. tools/check_code.py says why these are mistakes")
    print("No mistakes found in the code")


if __name__ == "__main__":
    main()
