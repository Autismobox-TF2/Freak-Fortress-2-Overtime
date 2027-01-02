"""The abilities that none of the other files is about."""
import math
import re
from cases import case, passive
from cases_menu import SP, mana, menu
from cases_minion import MIN, back, dead

M3, DUCK, JUMP = 33554432, 4, 2
SECOND = {"rage_target_boss": {"slot": "992", "character": {"name": "Second Boss", "class": "scout", "health_formula": "777"}}}
AMMO, MEDKIT, MEDIUM = (f"models/items/{name}.mdl" for name in ("ammopack_small", "medkit_small", "medkit_medium"))  # One for each case, because pickups stay for a while


def weapon(c, client, classname):
    """What px_weapons wrote last about a weapon: {"index": ..., "attributes": ...}"""
    found = [e.rest for e in c.tr.find("WEAPON", 0, c.end) if e.rest.startswith(f"{client} {classname} ")]
    return dict(re.findall(r"(\w+)=(\S*)", found[-1])) if found else {}


def value(c, client, prop):
    found = [e.rest.split() for e in c.tr.find("VALUE", 0, c.end)]
    return next((int(x[2]) for x in reversed(found) if x[:2] == [str(client), prop]), None)


def holds(c, client, classname, t):
    return classname in (c.at(client, "weapons", t) or "")


# ---- rage_stunsg
def buildings(c, kind):
    """[(time, state)] of each building of this kind"""
    return [[(t - c.t, s) for t, s in states] for states in c.tr.buildings.values() if states[0][1]["class"] == f"obj_{kind}"]


def hurt(c):
    """Which kinds of buildings lost health"""
    out = set()
    for kind in ("sentrygun", "dispenser", "teleporter"):
        for states in buildings(c, kind):
            before = [int(s["hp"]) for t, s in states if t < 0]
            after = [int(s["hp"]) for t, s in states if t >= 0]
            if before and after and min(after) < before[-1]:
                out.add(kind)
    return out


def off(c, kind="sentrygun"):
    """How long a building was off"""
    for states in buildings(c, kind):
        start = next((t for t, s in states if t >= 0 and s["disabled"] == "1"), None)
        end = next((t for t, s in states if start is not None and t > start and s["disabled"] == "0"), None)
        if end is not None:
            return end - start
    return None


ALL = ["at_sentry {e5} 90", "px_dispenser {e5} {e6}", "px_dispenser {e5} {e7} obj_teleporter", "wait 0.6"]
SENTRY = ["at_sentry {e5} 90", "wait 0.5"]
S, D, T = "sentrygun", "dispenser", "teleporter"
for number, kinds in {"1": {S}, "2": {D}, "3": {T}, "4": {S, D}, "5": {S, T}, "6": {D, T}, "7": {S, D, T}}.items():
    case("rage_stunsg", {"building": number, "distance": "3000", "delay": "0.1", "health": "0.5", "particle": "", "solo": "0.5", "duration": "0.5", "max": "0.5"}, lambda c, kinds=kinds: c.ok(hurt(c) == kinds, f"works on {sorted(hurt(c))}, should be {sorted(kinds)}"), pre=ALL, wait=1, post=["at_clear"])
NEAR = "150 200 250 300 350 400"
STUN = {"building": "1", "distance": "900", "delay": "0.1", "health": "1.0", "solo": "1.5", "particle": "ghost_smoke"}
case("rage_stunsg", STUN, lambda c: (c.eq("seconds off", off(c), 1.5, 0.3), c.ok(not hurt(c), "no damage with \"health\" at 1.0"), c.ok("ghost_smoke" in c.effects(), "its effect")), pre=SENTRY, wait=2.5, stage=NEAR, post=["at_clear"])
case("rage_stunsg", STUN, lambda c: c.eq("seconds off at level 3", off(c), 1.8, 0.2), pre=SENTRY + ["px_sentry {e5} level 3", "wait 0.1"], wait=2.5, stage=NEAR, post=["at_clear"])
case("rage_stunsg", {**STUN, "scaling": "false"}, lambda c: c.eq("seconds off at level 3 without scaling", off(c), 1.5, 0.15), pre=SENTRY + ["px_sentry {e5} level 3", "wait 0.1"], wait=2.5, stage=NEAR, post=["at_clear"])
case("rage_stunsg", {**STUN, "building": "4", "distance": "3000", "duration": "1.0", "add": "0.3", "max": "5", "scaling": "false"}, lambda c: c.eq("seconds off with two buildings", off(c), 1.6, 0.2), pre=ALL, wait=2.5, post=["at_clear"])
case("rage_stunsg", {**STUN, "building": "4", "distance": "3000", "duration": "1.0", "add": "2", "max": "1.3", "scaling": "false"}, lambda c: c.eq("the longest time", off(c), 1.3, 0.2), pre=ALL, wait=2.5, post=["at_clear"])
case("rage_stunsg", {**STUN, "ammo": "0.5"}, lambda c: c.eq("shells left of 100", (lambda b: float(b[0][-1][1]["shells"]) if b else None)(buildings(c, S)), 50, 1), pre=SENTRY + ["at_cond {b} 64 5", "px_sentry {e5} shells 100", "wait 0.1"], wait=0.6, stage=NEAR, post=["at_clear"])
def drops(c, what): return [(int(a[what]), int(b[what])) for (_, a), (t, b) in zip(buildings(c, S)[0], buildings(c, S)[0][1:]) if t >= 0 and int(a[what]) - int(b[what]) > 2] if buildings(c, S) else []
case("rage_stunsg", {**STUN, "rocket": "0.4", "ammo": "1.0"}, lambda c: (c.ok(len(drops(c, "rockets")) == 1 and drops(c, "rockets")[0][1] == int(drops(c, "rockets")[0][0] * 0.4), f"keeps 0.4 of its rockets {drops(c, 'rockets')}"), c.ok(not drops(c, "shells"), f"keeps its shells {drops(c, 'shells')}")), pre=SENTRY + ["at_cond {b} 64 5", "px_sentry {e5} level 3", "px_sentry {e5} shells 100", "px_sentry {e5} rockets 20", "wait 0.1"], wait=0.6, stage=NEAR, post=["at_clear"])
case("rage_stunsg", {**STUN, "health": "0.5", "distance": "300"}, lambda c: c.ok(not hurt(c) and off(c) is None, "not beyond the distance"), pre=ALL, wait=2, post=["at_clear"], nothing=True)
case("rage_stunsg", {**STUN, "health": "0"}, lambda c: c.ok(buildings(c, S) and not c.info(0.5, name="obj_sentrygun"), "destroys it"), pre=SENTRY, do=["slot", "wait 1", "px_info", "wait 0.2"], stage=NEAR, post=["at_clear"])
OWN = ["at_sentry {b} 90", "wait 0.5"]
# TF2 itself blocks damage to buildings of the same team
case("rage_stunsg", {**STUN, "health": "0.5", "friendly": "true"}, lambda c: c.eq("seconds off of the boss's own Sentry Gun", off(c), 1.5, 0.3), pre=OWN, wait=2.5, stage=NEAR, post=["at_clear"])
case("rage_stunsg", {**STUN, "health": "0.5"}, lambda c: c.ok(not hurt(c) and off(c) is None, "not the boss's own Sentry Gun"), pre=OWN, wait=1, stage=NEAR, post=["at_clear"], nothing=True)

# ---- rage_target_player
MAKE = ["px_target {b} {e1}", "at_slot {b} 992", "wait 0.9"]
def turned(c):
    e = c.e[1]
    return c.at(e, "boss", 0.9) in ("-", None) and c.at(e, "team", 0.9) != c.at(c.b, "team") and c.at(e, "alive", 0.9) == "1"
OFF = {"target": "false", "boss": "false", "enemies": "false", "allies": "false"}
for group in ("allies", "target"):
    case("rage_target_player", {**OFF, group: "true"}, lambda c: (c.ok(c.at(c.e[1], "boss", -0.03) == "Second Boss", "there was a second boss"), c.ok(turned(c), f"a normal player on the other team: {c.at(c.e[1], 'boss', 0.9)}"), c.ok(c.at(c.b, "boss", 0.9) not in ("-", None), "the boss stays")), pre=MAKE, extra=SECOND)
case("rage_target_player", {**OFF, "enemies": "true"}, lambda c: c.ok(c.at(c.e[1], "boss", 0.9) == "Second Boss", "a boss on the same team isn't an enemy"), pre=MAKE, extra=SECOND)
case("rage_target_player", {**OFF, "boss": "true"}, lambda c: c.ok(c.at(c.b, "boss", 0.9) not in ("-", None), "the last boss stays a boss"), nothing=True)
RIVALS = [*(f'rv_boss {{e{i}}} "{{title}}"' for i in range(3)), "wait 1.2", "px_place {e0} {b} 200 0 0", "px_place {e1} {b} 500 0 0", "px_place {e2} {b} 900 0 0", "wait 0.2"]
def players(c): return [i for i in range(3) if c.at(c.e[i], "boss", 0.9) in ("-", None)]
for chosen, more, want in (("enemies", {}, [0, 1]), ("enemies", {"distance": "300"}, [0]), ("nearest enemy", {}, [0]), ("aimed enemy", {}, [1])):
    case("rage_target_player", {**OFF, chosen: "true", **more}, lambda c, want=want: (c.ok(all(c.at(c.e[i], "boss", -0.03) not in ("-", None) for i in range(3)), "three enemy bosses"), c.ok(players(c) == want, f"turns into players {players(c)}, should be {want}. The last boss of a team stays"), c.ok(all(c.at(c.e[i], "alive", 0.9) == "1" for i in range(3)), "nobody dies")), pre=RIVALS + (["px_place {e1} {b} 500 200 0", "wait 0.1", "at_look {b} {e1}", "wait 0.2"] if chosen == "aimed enemy" else []), post=["at_look {b} 0", "px_setup 3"])
case("rage_target_player", {**OFF, "allies": "true", "distance": "300"}, lambda c: c.ok(c.at(c.e[1], "boss", 0.9) == "Second Boss", "not beyond the distance"), pre=MAKE + ["px_place {e1} {b} 600 0 0", "wait 0.1"], extra=SECOND)

# ---- spells and buttons
MENU = {"special_spell_menu": menu([SP(901, button="special")])}
AFTER = ["px_mana {b} 5", "wait 0.1", "slot", "wait 0.2", "px_mana {b} 5", "wait 0.1"]
case("rage_mana", {"mana": "5", "multiply": "0.5", "add": "7"}, lambda c: c.eq("mana of 50", mana(c, 9), 32, 0.5), do=AFTER, extra=MENU)
case("rage_mana", {"mana": "5", "multiply": "1", "add": "-80"}, lambda c: c.eq("never below 0", mana(c, 9), 0, 0.5), do=AFTER, extra=MENU)
case("rage_mana", {"mana": "5", "add": "40 ; 45"}, lambda c: c.between("mana of 50", mana(c, 9), 89.5, 95.5), do=AFTER, extra=MENU)
case("rage_mana", {"mana": "5", "add": "300"}, lambda c: c.eq("never above the maximum", mana(c, 9), 100, 0.5), do=AFTER, extra=MENU)
MODES = {"special_spell_menu": menu([SP(901, mode="0", button="special"), SP(902, mode="1", button="special"), SP(903, mode="2", button="special")])}
PRESS = [f"at_press {{b}} {M3} 0.12", "wait 0.4"]
def cast(c): return [s for _, s in c.slots(-9) if s in (901, 902, 903)]
case("rage_menu_mode", {"mode": "-1", "modes": "3", "low": "911"}, lambda c: (c.ok(cast(c) == [901, 902, 903, 901], f"spells of each mode {cast(c)}"), c.started(911, 912, 913)), do=PRESS + (["slot", "wait 0.3"] + PRESS) * 3, pre=["wait 0.5"], extra=MODES)
case("rage_menu_mode", {"mode": "2"}, lambda c: c.ok(cast(c) == [903], f"spell of the chosen mode {cast(c)}"), do=["slot", "wait 0.3"] + PRESS, pre=["wait 0.5"], extra=MODES)
BUTTON = {"special_button": {"button": "25", "cost": "0", "cooldown": "0", "limited": "true", "low": "904"}}
for add, want in (("false", 2), ("true", 4)):
    case("rage_button_uses", {"ability": "special_button", "uses": "2", "add": add}, lambda c, want=want: c.eq("uses after getting 2 twice", len([1 for _, s in c.slots() if s == 904]), want, 0), do=["slot", "wait 0.2", "slot", "wait 0.2"] + PRESS * 5, extra=BUTTON)
POWER = {"special_power": {"half": "0.3", "full": "0.6", "levels": "0.0", "low": "924"}}
KILLS = [f"px_kill {{e{i}}}" for i in range(8)] + ["wait 0.5"]
case("rage_power", {"levels": "0.0 ; 0.5 ; 1.0", "low": "914", "use": "0.5"}, lambda c: c.ok([s for _, s in c.slots() if 914 <= s <= 916] == [916, 915, 914], f"a lower level each time {c.slots()}"), pre=KILLS, do=["slot", "wait 0.3"] * 3, extra=POWER)
case("rage_power", {"levels": "0.0 ; 0.5 ; 1.0", "low": "917"}, lambda c: c.ok([s for _, s in c.slots() if 917 <= s <= 919] == [917], "the lowest level without power"), do=["slot", "wait 0.3"], extra=POWER)

# ---- rage_ability_management
def spell(low, **more): return {"name": f"LIST{low}", "cast_low": str(low), "cooldown": "0", "cost": "0", **{k: str(v) for k, v in more.items()}}
def spells(*items): return {str(i): s for i, s in enumerate(items)}
passive("rage_ability_management", {"slot": "0", "altfire": "false", "reload": "false", "special": "true", "cycler": "false", "spells": spells(spell(901, cost=95), spell(902, cost=30, cooldown=1.5, nocast_low=903))}, lambda c: (c.ok([s for _, s in c.slots() if s < 904] == [902, 903, 902], f"the second spell, its cooldown, and again {c.slots()}"), c.eq("rage left of 90", c.num(c.b, "rage", 3), 30, 1), c.ok(any("LIST901" in t and "LIST902" in t for t in c.texts(-3)), "names on the screen")),
        do=["wait 0.5", "at_rage {b} 90", "wait 0.1", "go"] + PRESS * 2 + ["wait 1.2"] + PRESS + ["wait 0.5"])
passive("rage_ability_management", {"slot": "41", "altfire": "false", "reload": "false", "special": "true", "cycler": "true", "spells": spells(spell(904, cost=10), spell(905, cost=20, consume="false"), spell(906, cost=80, nocast_low=907))}, lambda c: (c.ok([s for _, s in c.slots() if s > 903] == [904, 907, 905, 904], f"the last button goes back one spell each time, and too little rage for the third {c.slots()}"), c.eq("rage left of 50", c.num(c.b, "rage", 4), 30, 1)),
        do=["wait 0.5", "at_rage {b} 50", "wait 0.1", "go"] + (["at_slot {b} 41", "wait 0.2"] + PRESS) * 3 + ["at_slot {b} 41", "wait 0.3"])
passive("rage_ability_management", {"slot": "0", "altfire": "false", "reload": "false", "special": "true", "cycler": "false", "spells": spells(spell(908), spell(909, flags=32, delay=1))}, lambda c: (lambda t: c.ok(len(t) == 1 and t[0] > 1.5, f"not before its first cooldown and not in the air {t}"))([t for t, s in c.slots() if s == 909]),
        do=["go"] + PRESS + ["wait 0.8", "at_float {b} 200 0.5", "wait 0.1"] + PRESS + ["wait 1.2"] + PRESS, from_created=True)

# ---- special_menu_manager. The menu itself is only for real players
passive("special_menu_manager", {"tickrate": "0.1", "manas": {"5": {"name": "MP", "start": "20", "maximum": "60", "ontick": "1", "onkill": "0"}}, "spells": spells({"name": "A", "low": "901"})}, lambda c: (lambda v: (c.between("mana at the start", v[0], 20, 24), c.between("mana after 2 s", v[1], 36, 46), c.eq("the maximum", v[2], 60, 0.1)))([float(e.rest.split()[2]) for e in c.tr.find("MANA", 0, c.end)]), do=["px_mana {b} 5", "go", "wait 2", "px_mana {b} 5", "wait 4", "px_mana {b} 5", "wait 0.1"], from_created=True)
for key, (gain, do, want) in {"onkill": ("7", ["px_hit {e0} {b} 9999"], 7), "onhurt": ("0.01", ["px_hit {b} {e0} 1000 2"], 10), "ondamage": ("0.05", ["px_hit {e0} {b} 100"], 5), "onairblast": ("9", ["px_airblast {e2} {b}"], 9)}.items():
    passive("special_menu_manager", {"tickrate": "0.1", "manas": {"5": {"name": "MP", "start": "20", "maximum": "100", key: gain}}, "spells": spells({"name": "A", "low": "901"})}, lambda c, key=key, want=want: c.eq(key, (mana(c, 9) or 0) - (mana(c, 0.05) or 0), want, 0.6), do=["wait 0.5", "go", "px_mana {b} 5", *do, "wait 0.6", "px_mana {b} 5", "wait 0.1"])

# ---- special_airblast_speed
def blast(by, n=1, kind="tf_projectile_rocket", speed=400):
    return ["px_face {e1} -50 0", "go", f"px_shoot {{e1}} {kind} {speed} 20", "wait 0.05"] + [f"px_airblast {{{by}}} {{e1}} {kind}", "wait 0.15"] * n + ["px_info", "wait 0.1", "at_clear"]
def flying(c, kind="tf_projectile_rocket"): return next((i["speed"] for i in c.info(name=kind)), None)
ONLY = lambda who: {k: str(k == who).lower() for k in ("boss", "target", "enemies", "allies")}
for who, by in (("boss", "b"), ("enemies", "e2"), ("allies", "a")):
    passive("special_airblast_speed", {"multiplier": "1.5", "maximum": "3000", **ONLY(who)}, lambda c, who=who: c.eq(f"speed of 400 after an airblast by {who}", flying(c), 600, 15), do=["wait 0.3"] + blast(by))
    passive("special_airblast_speed", {"multiplier": "1.5", "maximum": "3000", **{k: str(k != who).lower() for k in ("boss", "enemies", "allies")}, "target": "false"}, lambda c, who=who: c.eq(f"no change by {who}", flying(c), 400, 15), do=["wait 0.3"] + blast(by))
passive("special_airblast_speed", {"multiplier": "1.5", "maximum": "3000", **ONLY("target")}, lambda c: c.eq("by the target", flying(c), 600, 15), do=["wait 0.3", "px_target {b} {e2}"] + blast("e2"))
passive("special_airblast_speed", {"multiplier": "1.2", "maximum": "3000", "enemies": "true"}, lambda c: c.eq("speed after three airblasts", flying(c), 691, 20), do=["wait 0.3"] + blast("e2", 3))
passive("special_airblast_speed", {"multiplier": "2", "maximum": "700", "enemies": "true"}, lambda c: c.eq("never above the maximum", flying(c), 700, 15), do=["wait 0.3"] + blast("e2", 3))

# ---- special_anchor
HOLD = ["at_cond {b} 64 9", "wait 0.4", "go", f"at_press {{b}} {DUCK} 3", "wait 4"]
passive("special_anchor", {"basic": "0.5", "full": "1.5", "speed": "100"}, lambda c: (c.between("resistance after s", (c.cond(c.b, 20, 0, 9) or (None,))[0], 0.4, 1.0), c.between("full resistance after s", (c.cond(c.b, 28, 0, 9) or (None,))[0], 1.4, 2.1), c.eq("speed while crouching", c.num(c.b, "speed", 2.5), 300, 5), c.ok("28" not in (c.at(c.b, "cond", 3.8) or "").split(","), "over after standing up"), c.eq("speed after", c.num(c.b, "speed", 3.8), c.num(c.b, "speed", -0.1) or 0, 5)), do=HOLD)
passive("special_anchor", {"basic": "0.3", "full": "9", "speed": "-1"}, lambda c: (c.ok(c.cond(c.b, 20, 0, 9), "resistance"), c.ok(c.cond(c.b, 28, 0, 9) is None, "not the full one yet"), c.eq("speed", c.num(c.b, "speed", 2), c.num(c.b, "speed", -0.1) or 0, 5)), do=HOLD)

# ---- special_weighdown
DIVE = ["wait 0.3", "go", "at_up {b} 500", "wait 0.25", f"at_press {{b}} {DUCK} 0.3 89", "wait 2"]
passive("special_weighdown", {"delay": "0.2", "gravity": "4", "velocity": "1200"}, lambda c: (c.ok(c.down(c.b, 0, 1.5) < -1100, f"falls at {c.down(c.b, 0, 1.5):.0f}"), c.ok(any(float(v) == 4 for _, v in c.tr.between(c.b, "gravity", c.t, c.t + 1.5)), "its gravity"), c.eq("gravity after landing", c.num(c.b, "gravity", 2.2), 1, 0.01)), do=DIVE)
passive("special_weighdown", {"delay": "5", "gravity": "4", "velocity": "1200"}, lambda c: c.ok(c.down(c.b, 0, 1.5) > -1000, f"not before its delay {c.down(c.b, 0, 1.5):.0f}"), do=DIVE, nothing=True)

# ---- special_wall_jump
WALL = ["wait 0.3", "at_wall {b} 200", "go", f"at_press {{b}} {JUMP} 0.1", "wait 0.6"]
passive("special_wall_jump", {"walljumps": "true"}, lambda c: c.between("upward speed off a wall", c.up(c.b, 0, 0.3), 180, 420), do=WALL)
passive("special_wall_jump", {"walljumps": "true", "wall_jump": "2.0"}, lambda c: c.between("upward speed off a wall, twice as high", c.up(c.b, 0, 0.3), 421, 900), do=WALL)
passive("special_wall_jump", {"walljumps": "false"}, lambda c: c.ok(c.up(c.b, 0, 0.3) < 50, f"no jump off a wall {c.up(c.b, 0, 0.3):.0f}"), do=WALL, nothing=True)
passive("special_wall_jump", {"walljumps": "true"}, lambda c: c.ok(c.up(c.b, 0, 0.3) < 50, "no jump without a wall"), do=["wait 0.3", "at_up {b} 300", "go", f"at_press {{b}} {JUMP} 0.1", "wait 0.6"], nothing=True)
KICK = "taunt_yeti_standee_engineer_kick"
def kicks(c): return [round(e.time - c.t, 2) for e in c.tr.find("SOUND", c.t, c.end) if KICK in e.rest]
HOP = ["wait 0.3", "at_wall {b} 300", "go"] + [f"at_press {{b}} {JUMP} 0.05", "wait 0.55"] * 9  # The game itself only lets a player jump twice a second
def presses(c): return [round(e.time - c.t, 2) for e in c.tr.find("PRESS", c.t, c.end)]
passive("special_wall_jump", {"stale": "true"}, lambda c: c.ok(2 <= len(kicks(c)) < len(presses(c)), f"longer between each wall jump, so some presses come too early {kicks(c)} {presses(c)}"), do=HOP)
passive("special_wall_jump", {"stale": "false"}, lambda c: c.ok(len(kicks(c)) == len(presses(c)) > 3, f"a wall jump for each press {kicks(c)} {presses(c)}"), do=HOP)
passive("special_wall_jump", {"wall_speed": "1.3"}, lambda c: (c.eq("top speed after a wall jump", c.num(c.b, "speed", 0.3), 1.3 * (c.num(c.b, "speed", -0.05) or 0), 5), c.eq("top speed on the ground again", c.num(c.b, "speed", 2.4), c.num(c.b, "speed", -0.05) or 0, 5)), do=WALL + ["wait 2"])
for double, left in (("true", 0), ("false", 1)):
    passive("special_wall_jump", {"double": double}, lambda c, left=left: (c.ok(c.up(c.b, 0, 0.3) > 180, "a wall jump"), c.eq("jumps in the air that are used up", value(c, c.b, "m_iAirDash"), left, 0), c.ok(bool(kicks(c)) != bool(left), f"its sound {kicks(c)}")), do=WALL[:-1] + ["wait 0.2", "px_value {b} m_iAirDash", "wait 0.1"])
AIR = ["wait 0.3", "at_up {b} 300", "wait 0.1", "go", f"at_press {{b}} {JUMP} 0.1", "wait 0.5"]
passive("special_wall_jump", {"double_jump": "1.0"}, lambda c: c.between("upward speed of a double jump", c.up(c.b, 0, 0.3), 150, 330), do=AIR, cls="scout")
passive("special_wall_jump", {"double_jump": "2.0", "double_speed": "1.5"}, lambda c: (c.between("upward speed of a double jump, twice as high", c.up(c.b, 0, 0.3), 331, 900), c.eq("top speed after a double jump", c.num(c.b, "speed", 0.3), min(520, 1.5 * (c.num(c.b, "speed", -0.05) or 0)), 5)), do=AIR, cls="scout")

# ---- kills
KILL = ["wait 0.3", "go", "px_hit {e2} {b} 9999"]
def packs(c, model=AMMO): return [i for i in c.info(name="tf_ammo_pack") if i["model"] == model]
passive("spawn_many_objects_on_kill", {"model": AMMO, "skin": "1", "amount": "6", "distance": "150"}, lambda c: (c.eq("pickups", len(packs(c)), 6, 0), c.ok(all(i["skin"] == 1 for i in packs(c)), "their skin"), c.between("height above who died", packs(c)[0]["pos"][2] - c.pos(c.e[2], -0.02)[2] if packs(c) else None, 140, 165)), do=KILL + ["px_info", "wait 0.3"])
passive("spawn_many_objects_on_kill", {"model": MEDKIT, "amount": "3"}, lambda c: c.ok(not packs(c, MEDKIT), "nothing when they die by themselves"), do=["wait 0.3", "go", "px_kill {e2}", "px_info", "wait 0.3"], nothing=True)
passive("spawn_many_objects_on_death", {"model": MEDIUM, "skin": "0", "amount": "n/3 + 4", "distance": "30"}, lambda c: c.between("pickups by formula", len(packs(c, MEDIUM)), 6, 8), do=["wait 0.3", "go", "px_kill {b}", "px_info", "wait 0.3"], ends_round=True)
passive("special_dissolve", {}, lambda c: (c.ok(c.dead(c.e[2]), "a kill"), c.ok(any("env_entity_dissolver" in e.rest for e in c.tr.find("MADE", c.t, c.end)), "the body dissolves")), do=KILL + ["wait 3"])
passive("special_cbs_multimelee", {"1": "416", "2": "416"}, lambda c: (c.ok("tf_weapon_shovel:416" in (c.at(c.b, "weapons", 0.6) or ""), f"the new melee weapon {c.at(c.b, 'weapons', 0.6)}"), c.ok("tf_weapon_shovel:416" in (c.at(c.b, "active", 0.6) or c.at(c.b, "weapons", 0.6) or ""), "in hand")), do=KILL + ["wait 0.8"])

# ---- special_democharge: a charge takes rage between the minimum and the maximum
for rage, left in ((50, 35), (5, 5), (95, 95)):
    passive("special_democharge", {"slot": "0", "button": "13", "minimum": "10", "maximum": "90", "rage": "15"}, lambda c, rage=rage, left=left: c.eq(f"rage of {rage} after a charge", c.num(c.b, "rage", 0.4), left, 1), do=["wait 0.3", f"at_rage {{b}} {rage}", "wait 0.1", "go", "at_cond {b} 17 0.3", "wait 0.6"])

# ---- special_noanims
for play in ("0", "1"):
    passive("special_noanims", {"custom model animation": play, "custom model rotates": str(1 - int(play))}, lambda c, play=play: (c.eq("m_bUseClassAnimations", value(c, c.b, "m_bUseClassAnimations"), int(play), 0), c.eq("m_bCustomModelRotates", value(c, c.b, "m_bCustomModelRotates"), 1 - int(play), 0)), do=["wait 0.5", "px_value {b} m_bUseClassAnimations", "px_value {b} m_bCustomModelRotates", "wait 0.1"])

# ---- special_projectile_model
SAW, PUMPKIN = "models/props_forest/saw_blade.mdl", "models/props_halloween/pumpkin_01.mdl"
def shown(c, kind): return next(((i["model"], i["scale"]) for i in c.info(name=kind)), None)
LOOKS = {"tf_projectile_rocket": {"model": SAW, "hitbox": "false", "scale": "1.5"}, "all": {"model": PUMPKIN, "hitbox": "false", "scale": "0.5"}}
passive("special_projectile_model", LOOKS, lambda c: (c.ok(shown(c, "tf_projectile_rocket") == (SAW, 1.5), f"a rocket {shown(c, 'tf_projectile_rocket')}"), c.ok(shown(c, "tf_projectile_arrow") == (PUMPKIN, 0.5), f"another projectile {shown(c, 'tf_projectile_arrow')}")), do=["wait 0.3", "px_face {b} -40 0", "go", "px_shoot {b} tf_projectile_rocket 500 20", "px_shoot {b} tf_projectile_arrow 500 20", "wait 0.1", "px_info", "wait 0.1", "at_clear"])
passive("special_projectile_model", LOOKS, lambda c: c.ok(shown(c, "tf_projectile_rocket") and shown(c, "tf_projectile_rocket")[0] != SAW, "not the rockets of others"), do=["wait 0.3", "px_face {e0} -40 0", "go", "px_shoot {e0} tf_projectile_rocket 500 20", "wait 0.1", "px_info", "wait 0.1", "at_clear"])

# ---- special_razorback_shield, held in place of the primary weapon
BACK = ["at_weapon {b} tf_weapon_handgun_scout_primary", "wait 0.4", "go"]
def lost(c, a, b): return (c.num(c.b, "hp", a) or 0) - (c.num(c.b, "hp", b) or 0)
passive("special_razorback_shield", {"secondary": "false", "durability": "250"}, lambda c: (c.ok(lost(c, -0.1, 0.25) < 5, f"blocks a hit of 100, lost {lost(c, -0.1, 0.25)}"), c.ok(holds(c, c.b, "handgun_scout_primary", 0.25), "still there"), c.ok(not holds(c, c.b, "handgun_scout_primary", 1.2), "breaks after its durability"), c.ok(lost(c, 1.2, 1.7) > 50, "then hits hurt again")), do=BACK + ["px_hit {b} {e0} 100 2", "wait 0.4", "px_hit {b} {e0} 100 2", "wait 0.2", "px_hit {b} {e0} 100 2", "wait 0.7", "px_hit {b} {e0} 100 2", "wait 0.5"])

# ---- rage_weapon_steal
STEAL = ["px_hit {e2} {b} 10", "wait 0.6", "px_hit {e3} {b} 10", "wait 0.6"]
case("rage_weapon_steal", {"slot": "100", "pickups": "true", "classswap": "true"}, lambda c: (c.ok(holds(c, c.e[2], "flamethrower", -0.05) and not holds(c, c.e[2], "flamethrower", 0.6), f"the Pyro loses the weapon in their hands {c.at(c.e[2], 'weapons', 0.6)}"), c.ok(holds(c, c.b, "flamethrower", 0.6), f"the boss has it {c.at(c.b, 'weapons', 0.6)}"), c.ok(c.at(c.b, "class", 0.6) == c.at(c.e[2], "class", 0.6), "and the class that goes with it"), c.ok(c.at(c.e[3], "weapons", 1.3) == c.at(c.e[3], "weapons", -0.05), "only one weapon for each use")), pre=["at_weapon {e2} tf_weapon_flamethrower", "wait 0.2"], do=["slot", "wait 0.1"] + STEAL)
case("rage_weapon_steal", {"slot": "100", "pickups": "false", "classswap": "false"}, lambda c: (c.ok(holds(c, c.e[2], "fireaxe:5", 0.6), f"a player whose melee weapon is stolen gets a normal one {c.at(c.e[2], 'weapons', 0.6)}"), c.ok(c.at(c.e[3], "weapons", 1.3) == c.at(c.e[3], "weapons", -0.05), "only one weapon for each use")), do=["slot", "wait 0.1"] + STEAL)

# ---- special_danmaku_changes
CHANGES = {"Classnames": {"tf_weapon_fireaxe": {"attributes": "2 ; 1.5"}, "tf_weapon_club": {"attributes": "2 ; 1.3"}}, "Indexes": {"3 193": {"attributes": "2 ; 1.7"}}}
def attributes(c, client, classname): return weapon(c, client, classname).get("attributes", "")
passive("special_danmaku_changes", CHANGES, lambda c: (c.ok("2:1.50" in attributes(c, c.e[2], "tf_weapon_fireaxe"), f"by classname {weapon(c, c.e[2], 'tf_weapon_fireaxe')}"), c.ok("2:1.70" in attributes(c, c.e[4], "tf_weapon_club"), f"by index, which wins over the classname {weapon(c, c.e[4], 'tf_weapon_club')}"), c.ok(weapon(c, c.e[3], "tf_weapon_bonesaw") and "2:1." not in attributes(c, c.e[3], "tf_weapon_bonesaw"), "not other weapons")), do=["wait 1", "px_weapons {e2}", "px_weapons {e3}", "px_weapons {e4}", "wait 0.1"], from_created=True)

# ---- special_danmaku_killtrack
def strange(c): return [int(m[1]) for e in c.tr.find("STRANGE", 0, c.end) for m in [re.search(r"tf_weapon_shovel .*raw=(-?\d+)", e.rest)] if m and e.rest.startswith(f"{c.b} ")]
passive("special_danmaku_killtrack", {}, lambda c: (lambda v: c.ok(len(v) == 2 and v[1] - v[0] == 2, f"kills on the weapon before and after two kills {v}"))(strange(c)), do=["wait 1", "px_hit {e1} {b} 9999", "wait 0.3", "px_strange {b}", "go", "px_hit {e2} {b} 9999", "wait 0.2", "px_hit {e3} {b} 9999", "wait 0.4", "px_strange {b}", "wait 0.1"])

# ---- special_danmaku_soul and rage_danmaku_resupply
SOUL = {"projectiles": "true", "rageonkill": "30", "critmulti": "2.0", "weapons": {"0": {"soldier": {"name": "tf_weapon_rocketlauncher", "index": "18"}}}, "other": {"0": {"soldier": {"name": "tf_weapon_shovel", "index": "416"}}},
        "difficulty": {"basediff": "1", "1": {"name": "Easy", "health": "0.5"}, "2": {"name": "Hard", "tf_weapon_rocketlauncher": {"attributes": {"fire rate bonus": "0.5"}}}}}
passive("special_danmaku_soul", SOUL, lambda c: (c.ok(holds(c, c.b, "rocketlauncher", 1), f"its weapon {c.at(c.b, 'weapons', 1)}"), c.ok(not holds(c, c.b, "shovel", 1), "in place of the others"), c.eq("health of the difficulty", c.num(c.b, "hp", 0.2), 15000, 200)), do=["wait 1.2"], from_created=True)
passive("special_danmaku_soul", {"classes": {"heavy": ""}, "difficulty": {"1": {"name": "Easy"}}, "weapons": {"0": {"heavy": {"name": "tf_weapon_fists", "index": "43"}, "soldier": {"name": "tf_weapon_shovel", "index": "416"}}}}, lambda c: (c.eq("class", c.num(c.b, "class", 1), 6, 0), c.ok(holds(c, c.b, "fists:43", 1) and not holds(c, c.b, "shovel", 1), f"the weapon of that class {c.at(c.b, 'weapons', 1)}")), do=["wait 1.2"], from_created=True)
passive("special_danmaku_soul", SOUL, lambda c: c.eq("rage for a kill", (c.num(c.b, "rage", 0.4) or 0) - (c.num(c.b, "rage", -0.05) or 0), 30, 1), do=["wait 0.5", "go", "px_hit {e2} {b} 9999", "wait 0.5"])
case("rage_danmaku_resupply", {"difficulty": "1"}, lambda c: (c.ok("6:0.50" in weapon(c, c.b, "tf_weapon_rocketlauncher").get("attributes", ""), f"the weapon of the next difficulty {weapon(c, c.b, 'tf_weapon_rocketlauncher')}"), c.ok(all(r["end"] for r in c.new("tf_projectile", -1)), "its rockets are gone")), pre=["wait 0.4", "px_face {b} -60 0", "px_shoot {b} tf_projectile_rocket 300 10"], do=["slot", "wait 1.5", "px_weapons {b}", "wait 0.1"], extra={"special_danmaku_soul": SOUL})
case("rage_danmaku_resupply", {"section": "other", "reequip": "1"}, lambda c: (c.ok(holds(c, c.b, "shovel", 0.5) and not holds(c, c.b, "rocketlauncher", 0.5), "weapons of the section"), c.ok(holds(c, c.b, "rocketlauncher", 1.6), "and its own after the time")), pre=["wait 0.4"], wait=1.9, extra={"special_danmaku_soul": SOUL})

passive("special_danmaku_soul", {**SOUL, "critmulti": "0.5"}, lambda c: (c.eq("damage of a critical hit of 40, which is 120 without the ability", (c.dmg(c.e[1]) or [None])[0], 60, 2), c.eq("damage of another hit", (c.dmg(c.e[2]) or [None])[0], 40, 2)), do=["wait 0.5", "go", "px_hit {e1} {b} 40 1048576", "px_hit {e2} {b} 40", "wait 0.4"])
# ---- rage_danmaku_condition
case("rage_danmaku_condition", {"damage": "3", "duration": "1.2", "conditions": {"28": "1.0", "32": "0.5"}}, lambda c: (c.eq_cond(c.b, 28, 1.0), c.eq_cond(c.b, 32, 0.5), c.eq("damage of 20", (c.dmg(c.e[1]) or [None])[0], 60, 3), c.eq("damage after it ends", (c.dmg(c.e[1], 1.3) or [None])[0], 20, 2)), do=["slot", "wait 0.3", "px_hit {e1} {b} 20", "wait 1.2", "px_hit {e1} {b} 20", "wait 0.3"])
def scared(c): return sorted((c.e.index(int(e.rest.split()[0])), e.rest[-5]) for e in c.tr.find("SOUND", c.t - 0.05, c.end) if "weapons/explode" in e.rest and int(e.rest.split()[0]) in c.e)
case("rage_danmaku_condition", {"scare": "400"}, lambda c: c.ok(scared(c) == [(0, "6"), (1, "7")], f"each enemy near enough has the sound of their class {scared(c)}"), boss_kind="reactions")
case("rage_danmaku_condition", {"scare": "0"}, lambda c: c.ok(not scared(c), f"nobody says something {scared(c)}"), boss_kind="reactions", nothing=True)

# ---- robots
# A sound that an ability replaces never gets to the test plugin, so only the voice of the enemy is left
VOICE = ["wait 0.5", "go", "px_sound {b} vo/soldier_battlecry01.mp3", "px_sound {e1} vo/soldier_battlecry02.mp3", "wait 0.2"]
STEP = ["wait 0.5", "go", "px_sound {b} player/footsteps/concrete1.wav", "wait 0.2"]
passive("special_robot", {"giant": "0"}, lambda c: c.ok(c.sounds_like("vo/soldier_battlecry02") and not c.sounds_like("vo/soldier_battlecry01"), f"another voice for the boss only {c.sounds()}"), do=VOICE)
passive("special_robot", {"giant": "1"}, lambda c: c.ok(c.sounds_like("vo/soldier_battlecry02") and not c.sounds_like("vo/soldier_battlecry01"), f"another voice for the boss only {c.sounds()}"), do=VOICE)
passive("special_robot", {"giant": "1"}, lambda c: (c.ok(c.sounds_like("giant_soldier"), f"sounds of a giant {c.sounds()}"), c.ok(c.sounds_like("giant_soldier_loop", -9), "its engine")), do=STEP, from_created=True)
passive("special_robot", {"giant": "2"}, lambda c: c.ok(c.sounds_like("sentrybuster"), f"a Sentry Buster {c.sounds(-9)}"), do=STEP, from_created=True)
for vip, word in (("1", "eng"), ("2", "spy"), ("3", "sentry_buster")):
    passive("special_robot", {"vip": vip}, lambda c, word=word: c.ok([s for s in c.sounds(-9) if "mvm" in s.lower() and word in s.lower().split("mvm", 1)[1]], f"the announcer tells that it is there {c.sounds(-9)}"), do=["wait 5"], extra={"special_announcer": {}}, from_created=True)
passive("special_robot", {"vip": "0"}, lambda c: c.ok(not [s for s in c.sounds(-9) if "announcer" in s.lower() or "vo/mvm_" in s.lower()], f"the announcer says nothing {c.sounds(-9)}"), do=["wait 5"], extra={"special_announcer": {}}, from_created=True, nothing=True)
ROBOT = {**MIN, "special_robot": {"giant": "0", "plugin_name": "ff2r_minion_abilities"}}
# A minion is someone of the boss's own team first, which is the ally. TF2 only lets a player use "kill", which the ability does, once in 5 seconds
HIT = ["px_place {a} {b} 60 0 0", "at_look {b} {a}", "at_rage {b} 20", "wait 0.2", "go", "at_press {b} 1 0.5", "wait 0.9", "at_look {b} 0"]
def refund(c): c.ok(c.at(c.a, "minion", -0.05) == "1" and c.at(c.a, "boss", -0.05) != "-", f"the ally is a minion {c.at(c.a, 'boss', -0.05)}"), c.eq(f"rage for one minion with {c.num(c.a, 'hp', -0.05)} of {c.num(c.a, 'maxhp', -0.05)} health", (c.num(c.b, "rage", 0.8) or 0) - (c.num(c.b, "rage", -0.05) or 0), 10, 1), c.ok(c.dead(c.a), "the minion dies")
passive("special_minion_master", {"boss refund": "10"}, refund, do=["wait 5.5", "at_slot {b} 991", "wait 1"] + HIT, extra={"rage_minions": {"slot": "991", "amount": "1", "character": ROBOT}})
passive("special_minion_master", {"boss refund": "20", "refund by health": "true"}, refund, do=["wait 5.5", "at_slot {b} 991", "wait 1", "px_hp {a} 0.5"] + HIT, extra={"rage_minions": {"slot": "991", "amount": "1", "character": ROBOT}}, weak=True)
passive("special_minion_master", {"boss refund": "10"}, refund, do=["wait 5.5", "at_slot {b} 991", "wait 1", "at_slot {b} 990", "wait 1"] + HIT, extra={"rage_minions_a": {"slot": "991", "amount": "1", "low prio": "true", "character": ROBOT}, "rage_minions_b": {"slot": "990", "amount": "1", "character": {**ROBOT, "name": "Other Minion"}}})
passive("special_announcer", {}, lambda c: c.ok(c.sounds_like("all_dead") or c.sounds_like("mvm"), f"its line after four deaths {c.sounds()}"), do=["wait 0.3", "go"] + [f"px_kill {{e{i}}}" for i in range(4, 8)] + ["wait 2"])
def teleporter(c):
    where = [tuple(map(float, e.rest.split()[2].split(","))) for e in c.tr.find("TELEPORTER", 0, c.end)]
    return where[-1] if where else None
def started(c):  # They start there once they press a button. The ally can become a minion too
    return sorted(round(math.dist(teleporter(c), c.pos(p, 0.6))) for p in (c.a, c.e[0]) if c.at(p, "minion", 0.1) == "1" and c.pos(p, 0.6))
passive("special_mvm_teleporter", {}, lambda c: c.ok(started(c) and started(c)[0] < 120, f"units between the minion and the Teleporter {started(c)}"), pre=["px_kill {a}"] + dead(0), do=["px_teleporter {b} {e7}", "wait 6.5", "at_slot {b} 991", "wait 2.3", "go", "at_press {e0} 1 0.1", "at_press {a} 1 0.1", "wait 0.8", "at_clear"], extra={"rage_minions": {"slot": "991", "amount": "2", "weapons only": "true", "character": MIN}})
passive("special_mvm_teleporter", {}, lambda c: c.ok(buildings(c, T), "a Teleporter without a builder gives no errors"), do=["go", "px_dispenser {e5} {e6} obj_teleporter", "wait 2.5", "at_clear"])
passive("special_bomb_point", {"minions": "false"}, lambda c: (c.ok(any("atom_bomb" in i["model"] for i in c.info(name="item_teamflag")), f"a bomb {c.info(name='item_')[:1]}"), c.ok(any(i["owner"] in (c.b, c.a) for i in c.info(name="item_teamflag")), "carried by the boss's team")), do=["wait 0.3", "go", "px_output tf_logic_arena OnCapEnabled", "wait 1", "px_info", "wait 0.1", "px_kill {b}", "wait 0.3"], ends_round=True)
