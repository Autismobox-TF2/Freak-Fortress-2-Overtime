"""Compares what happened in the game with what docs/targets.md says"""
import collections
import random
import re

import cases


def read(lines):
    facts, seen, ended, fails = collections.defaultdict(dict), collections.defaultdict(dict), set(), []
    for line in lines:
        kind, _, rest = line.partition(" ")
        if kind == "FACT":
            number, name, *x = rest.split(" ")
            x = [float(i) for i in x]
            facts[int(number)][name] = dict(zip(("x", "y", "z", "eyes", "health", "most", "damage", "class", "alive", "ally", "boss", "minion", "thing", "tall"), x))
        elif kind == "SEEN":
            number, name, keys = rest.split(" ", 2)
            seen[int(number)].setdefault(name, {}).update({k.rpartition("@")[0]: float(k.rpartition("@")[2]) for k in keys.split("|") if "@" in k})
        elif kind == "END":
            ended.add(int(rest))
        elif kind == "FAIL":
            fails.append(line)
    return facts, seen, ended, fails


def scene(facts, buildings, sentries=False):
    b = dict(facts["B"])
    out = {}
    for name, f in facts.items():
        g = dict(f, x=f["x"] - b["x"], y=f["y"] - b["y"], **{"class": int(f["class"])})
        if buildings:
            g["feet"] = g["z"]
            g["z"] += 280 if buildings == "packs" or sentries else 0
            health = 0 if buildings == "packs" else f["thing"]
            g.update(health=health, most=100 if health else 0, middle=g["z"] + f["tall"] / 2, top=g["z"] + f["tall"])
        out[name] = g
    result = cases.Scene(out, bool(buildings))
    result.packs = buildings == "packs"
    return result


NOISE = re.compile("heard:|sound:.*([Pp]ain|footsteps|vo/|physics/)|slot |condition 47$|hurt|hits? |less health|alive|active|boss |fast|moved|falling|message:(Hud|VGUI)")


def answers(case, facts):
    """Every right set of people"""
    if case["kind"] == "hurts":
        return {frozenset(case["hurt"])}
    extra = cases.SETTINGS.get(case["key"], {})
    s = scene(facts[case["number"]], case["kind"] if case["kind"] in ("buildings", "packs") else "", case["kind"] == "buildings" and "dispensers" not in case["scene"])
    never = set(extra.get("_never", "").split())
    if extra.get("_ground"):
        never |= {n for n, f in s.f.items() if f["z"] > 50}
    if extra.get("_dry") and "water" in case["scene"]:
        never |= cases.WATER
    return {frozenset(a) - never for parts in near(case["parts"]) for a in s.expected(parts, case["scene"], case["place"], case["kind"])}


def near(parts):
    """The same parts, and with areas that are a little smaller or larger: somebody right at an edge can be in or out"""
    yield parts
    rng = random.Random(1)
    for _ in range(40):
        new = [dict(p) for p in parts]
        for p in new:
            for key, most in {"distance": 4, "min distance": 4, "around distance": 2, "height": 3, "width": 3, "angle": 0.6}.items():
                if float(p.get(key, 0)) > 1:
                    p[key] = str(float(p[key]) + rng.choice((-most, 0, most)))
        yield new


def signs(mine, facts, seen):
    """What shows that somebody is affected: what is always right for everyone, nobody and the target"""
    extra = cases.SETTINGS.get(mine[0]["key"], {})
    if "_see" in extra:
        return re.compile(f"({extra['_see']})$")
    some = [c for c in mine if c["variant"] in ("all", "nobody", "who target") and len(facts[c["number"]]) == len(cases.PEOPLE)]
    keys = {k for c in some for own in seen[c["number"]].values() for k in own if not NOISE.match(k)}
    right = [k for k in keys if all(frozenset(n for n, own in seen[c["number"]].items() if k in own) in answers(c, facts) for c in some)]
    return re.compile("(" + "|".join(re.escape(k) for k in sorted(right)) + ")$") if right else None


def report(chosen, lines, errors, code, server):
    facts, seen, ended, fails = read(lines)
    mine = collections.defaultdict(list)
    for c in chosen:
        mine[c["key"]].append(c)
    bad = list(fails)
    good = 0
    for ability, list_ in mine.items():
        sign = signs(list_, facts, seen)
        if not sign:
            bad.append(f"{ability}: no sign of an effect, see ABILITIES in tests/effects/cases.py")
            continue
        extra = cases.SETTINGS.get(ability, {})
        same = {n: extra["_same"][0] for n in extra.get("_same", [])}
        ok = 0
        for c in list_:
            what = f"{ability}, {c['variant']} {c['parts']}"
            if c["number"] not in ended or len(facts[c["number"]]) < len(cases.PEOPLE):
                bad.append(f"{what}: did not run")
                continue
            sets = {frozenset(same.get(n, n) for n in a) for a in answers(c, facts)}
            got = frozenset(same.get(n, n) for n, own in seen[c["number"]].items() if n not in extra.get("_ignore", "").split() and any(sign.match(k) and at <= extra.get("_until", 99) for k, at in own.items()))
            got -= set(c.get("maybe", ())) - set().union(*sets)
            if got in sets:
                ok += 1
            else:
                want = " or ".join(sorted(" ".join(sorted(x)) or "nobody" for x in sets)[:4])
                bad.append(f"{what}: affected {' '.join(sorted(got)) or 'nobody'}, expected {want}")
        good += ok
        print(f"{ability}: {ok} of {len(list_)} right, seen by {sign.pattern[1:-2]}"[:300])
    different = list(dict.fromkeys(re.sub(r"^L [\d/]+ - [\d:]+: ", "", e) for e in errors))
    different = [e for e in different if e and not e.startswith(("SourceMod error session", "Info (map ", "Error log file"))]
    if not any(l.startswith("DONE") for l in lines):
        bad.append(f"the game stopped before the end, exit code {code}")
    for line in bad:
        print("FAIL", line)
    if different:
        print("SourceMod's error log:\n" + "\n".join(different[:60]))
    print(f"{good} cases passed, {len(bad)} failed, {len(different)} different lines in the error log")
    return not bad and not different
