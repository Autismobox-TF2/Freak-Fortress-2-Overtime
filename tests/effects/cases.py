"""What is used in the game, and who should be affected according to docs/targets.md"""
from itertools import combinations, permutations
import json
import math
import pathlib
import random
import re

REPO = pathlib.Path(__file__).resolve().parents[2]
PEOPLE = ["B", "A1", "A2", "A3", "E1", "E2", "E3", "E4", "E5", "E6", "E7", "E8"]
MARKED, WATER, TARGET = {"A1", "E2", "E5"}, {"E5"}, "E3"
LOOKING = {"E1", "E4", "A3"}
CLASSES = ["", "scout", "sniper", "soldier", "demoman", "medic", "heavy", "pyro", "spy", "engineer"]
HOLDING = ["melee", "primary", "primary", "other", "primary", "primary", "primary", "secondary", "melee", "primary", "melee", "melee"]
LOOK = (0.0, 450.0, 0.0)

# One section for every choice and every condition. "scene" is what the players do for it
def v(name, *parts, scene=""):
    return name, {"parts": [dict(part) for part in parts], "scene": scene}


VARIANTS = dict([
    v("all", {"who": "enemies, allies, boss"}),
    v("nobody", {"distance": "1"}),
    v("who target", {"who": "target"}),
    v("who enemies", {"who": "enemies"}),
    v("who allies", {"who": "allies"}),
    v("who boss", {"who": "boss"}),
    v("who other bosses", {"who": "other bosses"}),
    v("who minions", {"who": "minions"}),
    v("who spot", {"who": "spot", "around": "look"}),
    v("who spot of target", {"who": "spot", "around": "target"}),
    v("who random spot", {"who": "random spot", "around": "look", "distance": "10", "count": "3"}),
    v("around look", {"around": "look", "distance": "200"}),
    v("around boss", {"around": "boss", "distance": "300"}),
    v("around target", {"around": "target", "distance": "330"}),
    v("around enemies", {"who": "allies", "around": "enemies", "distance": "250"}),
    v("around allies", {"around": "allies", "distance": "250"}),
    v("around aimed enemy", {"around": "aimed enemy", "distance": "360"}),
    v("around nearest enemy", {"around": "nearest enemy", "distance": "250"}),
    v("around random enemy", {"around": "random enemy", "distance": "60"}),
    v("around distance", {"around": "look", "around distance": "300", "distance": "260"}),
    v("around distance of players", {"around": "enemies", "around distance": "200", "distance": "60"}),
    v("forward", {"forward": "300", "distance": "200"}),
    v("right", {"right": "400", "distance": "150"}),
    v("up", {"up": "100", "height": "50"}, scene="air"),
    v("distance", {"distance": "440"}),
    v("min distance", {"min distance": "440"}),
    v("height", {"height": "60"}, scene="air"),
    v("angle", {"angle": "28"}),
    v("width", {"width": "150"}),
    v("visible", {"visible": "true"}),
    v("count", {"count": "2"}),
    v("count percent", {"count": "50%"}),
    v("skip", {"count": "2", "skip": "2"}),
    v("keep", {"count": "1", "keep": "true"}),
    v("order closest", {"order": "closest", "count": "2"}),
    v("order farthest", {"order": "farthest", "count": "2"}),
    v("order crosshair", {"order": "crosshair", "count": "2"}),
    v("order random", {"order": "random", "count": "2"}),
    v("order lowest health", {"order": "lowest health", "count": "2"}),
    v("order highest health", {"order": "highest health", "count": "1"}),
    v("order most damage", {"order": "most damage", "count": "1"}, scene="damage"),
    v("class", {"class": "medic, sniper"}),
    v("min health", {"min health": "65%"}),
    v("max health", {"max health": "50%"}),
    v("max health in numbers", {"max health": "100"}),
    v("state ground", {"state": "ground"}, scene="air"),
    v("state air", {"who": "enemies, allies", "state": "air"}, scene="air"),
    v("state water", {"state": "water"}, scene="water"),
    v("condition", {"condition": "30, 24"}, scene="marked"),
    v("without", {"without": "30"}, scene="marked"),
    v("holding primary", {"holding": "primary"}),
    v("holding secondary", {"holding": "secondary"}),
    v("holding melee", {"who": "enemies, boss", "holding": "melee"}),
    v("holding other", {"who": "enemies, allies", "holding": "other"}),
    v("looks at boss", {"looks at boss": "true"}),
    v("looks away", {"who": "enemies, allies", "looks at boss": "false"}),
    v("look angle", {"looks at boss": "true", "look angle": "2"}),
    v("chance none", {"chance": "0%"}),
    v("chance all", {"chance": "100%"}),
    v("cooldown", {"count": "2", "cooldown": "30"}, scene="twice"),
    v("again with keep", {"count": "2", "keep": "true"}, scene="swap"),
    v("again with chance", {"count": "2", "chance": "100%"}, scene="swap"),
    v("again around random enemy", {"around": "random enemy", "around distance": "200", "distance": "60"}, scene="swap"),
    v("two parts", {"around": "look", "distance": "200"}, {"who": "enemies, allies", "count": "2"}, {"who": "target"}),
])

# What the others can be combined with in the random ones
RANDOM = 4


def code_choices():
    """Every setting and every choice that freak_fortress_2/targets.sp reads"""
    code = (REPO / "addons/sourcemod/scripting/freak_fortress_2/targets.sp").read_text()
    shared = (REPO / "addons/sourcemod/scripting/freak_fortress_2/parts.sp").read_text()
    keys = set(re.findall(r'\b(?:part|cfg)\.Get\w+\("([^"]+)"', code)) | {"distance"}
    keys -= {"targets", "only if", "kept", "kept around", "amount"}
    lists = re.findall(r'Names\[\]\[\] = \{([^}]*)\}', code)
    choices = {("who", x) for l in lists if "random spot" in l for x in re.findall(r'"([^"]+)"', l)}
    choices |= {("state", x) for l in lists if '"ground"' in l for x in re.findall(r'"([^"]+)"', l)}
    choices |= {("holding", x) for l in lists if '"melee"' in l for x in re.findall(r'"([^"]+)"', l)}
    choices |= {("order", x) for x in re.findall(r'StrEqual\(order, "([^"]+)"', code)}
    groups = re.findall(r'"([^"]+)"', re.search(r'GroupNames\[\]\[\] = \{([^}]*)\}', shared)[1])
    choices |= {("around", x) for x in groups if x != "targets"} | {("around", x) for x in re.findall(r'StrEqual\(around, "([^"]+)"', code)}
    return keys, choices


def missing_variants():
    keys, choices = code_choices()
    parts = [part for variant in VARIANTS.values() for part in variant["parts"]]
    used = {key for part in parts for key in part}
    have = {(key, x.strip()) for part in parts for key, value in part.items() for x in value.split(",")}
    return sorted(keys - used) + sorted(f"{a} {b}" for a, b in choices - have)


def random_parts(rng, place):
    """Some settings together. The chooser itself is tested with far more of them in targets_random.sp"""
    part = {"who": rng.choice(["enemies", "enemies, allies", "enemies, allies, boss", "enemies, target"])}
    if rng.random() < 0.7:
        part["around"] = rng.choice(["look", "boss", "target", "nearest enemy", "aimed enemy"])
        part["distance"] = str(rng.choice([300, 400, 500, 600]))
    for key, values in {"min distance": [100, 180], "angle": [60, 100], "visible": ["true"], "skip": [1], "class": ["soldier, sniper, pyro, heavy"], "min health": ["50%"], "max health": ["75%"], "looks at boss": ["false"], "forward": [100], "right": [-100]}.items():
        if rng.random() < 0.25:
            part[key] = str(rng.choice(values))
    if rng.random() < 0.6:
        part["count"] = str(rng.choice([1, 2, 3, "50%"]))
        part["order"] = rng.choice(["closest", "farthest", "crosshair", "lowest health", "highest health"])
    return part


# ---- who should be affected

class Scene:
    def __init__(self, facts, buildings=False):
        self.f = facts      # name: dict of x, y, z, eyes, health, most, damage, class, ally, boss, minion
        self.buildings = buildings
        self.look = LOOK
        b = facts["B"]
        d = (LOOK[0], LOOK[1], LOOK[2] - b["eyes"])
        n = math.hypot(*d)
        self.dir = tuple(x / n for x in d)

    def pos(self, n):
        return (self.f[n]["x"], self.f[n]["y"], self.f[n]["z"])

    def feet(self, n):
        """Of the player, also when this is about buildings"""
        return (self.f[n]["x"], self.f[n]["y"], self.f[n].get("feet", self.f[n]["z"]))

    def off(self, n):
        """Degrees from the boss's crosshair"""
        b = self.f["B"]
        top = self.f[n]["middle"] if self.buildings else self.f[n]["eyes"]
        to = (self.f[n]["x"], self.f[n]["y"], top - b["eyes"])
        size = math.hypot(*to) or 1.0
        return math.degrees(math.acos(max(-1.0, min(1.0, sum(a * c for a, c in zip(to, self.dir)) / size))))

    def line(self, n):
        """Distance between the line of sight and the body"""
        b, p = self.f["B"], self.f[n]
        best = 99999.0
        top = p["top"] if self.buildings else p["eyes"]
        for i in range(201):
            at = (p["x"], p["y"], p["z"] + (top - p["z"]) * i / 200 - b["eyes"])
            along = sum(a * c for a, c in zip(at, self.dir))
            if along > 0:
                best = min(best, math.dist(at, tuple(x * along for x in self.dir)))
        return best

    def spots(self, part):
        """Each possible list of spots: more than one when it is random"""
        around = part.get("around", "boss")
        limit = float(part.get("around distance", 99999))
        enemies = [n for n in PEOPLE if not self.f[n]["ally"] and n != "B"]
        allies = [n for n in PEOPLE if self.f[n]["ally"] and n != "B"]
        near = lambda names: [n for n in names if math.dist(self.feet(n), self.feet("B")) <= limit]
        closest = lambda names: sorted(names, key=lambda n: math.dist(self.feet(n), self.feet("B")))[:1]
        if around == "look":
            eyes = self.f["B"]["eyes"]
            far = math.dist(self.look, (0, 0, eyes))
            at = self.look if far <= limit else (self.dir[0] * limit, self.dir[1] * limit, eyes + self.dir[2] * limit)
            lists = [[("", at)]]
        elif around == "random enemy":
            lists = [[(n, self.feet(n))] for n in near(enemies)]
        else:
            names = {"boss": ["B"], "target": [TARGET], "enemies": near(enemies), "allies": near(allies), "aimed enemy": ["E1"], "nearest enemy": closest(near(enemies))}[around]
            lists = [[(n, self.feet(n)) for n in names]]
        # Everyone looks away from the boss, or at it
        out = []
        for spots in lists:
            moved = []
            for n, at in spots:
                f, r, u = (float(part.get(k, 0)) for k in ("forward", "right", "up"))
                if f or r or u:
                    x, y = (0.0, 1.0) if n in ("", "B") else (at[0], at[1])
                    if n in LOOKING:
                        x, y = -x, -y
                    size = math.hypot(x, y)
                    x, y = x / size, y / size
                    at = (at[0] + x * f + y * r, at[1] + y * f - x * r, at[2] + u)
                moved.append((n, at))
            out.append(moved)
        return out or [[]]

    def is_who(self, n, who):
        f = self.f[n]
        if "target" in who and n == TARGET:
            return True
        if n == "B":
            return "boss" in who
        if ("allies" if f["ally"] else "enemies") in who:
            return True
        return ("other bosses" in who and f["boss"]) or ("minions" in who and f["minion"])

    def fits(self, n, part, spots, scene):
        f = self.f[n]
        who = [x.strip() for x in part.get("who", "enemies").split(",")]
        if not self.packs and not self.is_who(n, who):
            return False
        most, least, height = float(part.get("distance", 99999)), float(part.get("min distance", 0)), float(part.get("height", 0))
        away = [math.dist(self.pos(n), at) for _, at in spots]
        if not any(least <= d <= most and (not height or abs(f["z"] - at[2]) <= height) for d, (_, at) in zip(away, spots)):
            return False
        own = n == "B" and not self.buildings
        if not own:
            if float(part.get("angle", 0)) and self.off(n) >= float(part["angle"]):
                return False
            if float(part.get("width", 0)) and self.line(n) > float(part["width"]) / 2:
                return False
            if part.get("visible") == "true" and n == "E6":
                return False
        limit = lambda x: f["most"] * float(x[:-1]) / 100 if x.endswith("%") else float(x)
        if "min health" in part and f["health"] < limit(part["min health"]) or "max health" in part and f["health"] > limit(part["max health"]):
            return False
        if part.get("chance") == "0%":
            return False
        if self.buildings:
            return True
        items = lambda key: [x.strip() for x in part[key].split(",")]
        if "class" in part and CLASSES[f["class"]] not in items("class"):
            return False
        if "state" in part:
            state = "water" if "everyone wet" in scene or "water" in scene and n in WATER else "air" if f["z"] > 50 else "ground"
            if state not in items("state"):
                return False
        marked = "marked" in scene and n in MARKED
        if "condition" in part and not marked or "without" in part and marked:
            return False
        if "holding" in part and ("melee" if f["boss"] else HOLDING[PEOPLE.index(n)]) not in items("holding"):
            return False
        if "looks at boss" in part and n != "B":
            looks = n in LOOKING and (float(part.get("look angle", 45)) > math.degrees(math.atan2(abs(f["eyes"] - self.f["B"]["eyes"]), math.hypot(f["x"], f["y"]))))
            if looks != (part["looks at boss"] == "true"):
                return False
        return True

    packs = False

    def chosen(self, part, scene, spots):
        """Everyone who fits in the right order, how many of them, and if the order is random"""
        who = [x.strip() for x in part.get("who", "enemies").split(",")]
        if set(who) <= {"spot", "random spot"} and not self.packs or not spots:
            return [], 0, False
        people = [n for n in PEOPLE if self.fits(n, part, spots, scene)]
        away = lambda n: min(math.dist(self.pos(n), at) for _, at in spots)
        order = part.get("order", "closest")
        if self.buildings and order == "most damage":
            order = "closest"
        key = {"closest": away, "farthest": lambda n: -away(n), "crosshair": lambda n: 360.0 if n == "B" and not self.buildings else self.off(n), "lowest health": lambda n: self.f[n]["health"],
               "highest health": lambda n: -self.f[n]["health"], "most damage": lambda n: -self.f[n]["damage"], "random": lambda n: 0}[order]
        people.sort(key=key)
        count = part.get("count", "")
        most = math.ceil(len(people) * float(count[:-1]) / 100 - 1e-6) if count.endswith("%") else int(count) if count else len(people)
        skip = int(part.get("skip", 0))
        if order == "random" or self.packs and "health" in order:     # Packs have no health
            return people, min(most, max(0, len(people) - skip)), True
        left = people[skip:skip + most]
        return left, len(left), False

    def expected(self, parts, scene, place=False, kind=""):
        """Every set of people that is right, each in order. L is the spot where the boss looks"""
        answers = [[]]
        for part in parts:
            who = [x.strip() for x in part.get("who", "enemies").split(",")]
            new = []
            for before in answers:
                for spots in self.spots(part):
                    here = []
                    if place and ("spot" in who or "random spot" in who):
                        here = [n or "L" for n, _ in spots]
                    people, count, any_of = self.chosen(part, scene, spots)
                    if "twice" in scene:    # The ones of the first time have to wait
                        rest = [dict(part, skip=str(count))] if count else [part]
                        people, count, any_of = self.chosen(rest[0], scene, spots)
                    for some in (permutations(people, count) if any_of and count <= 2 else combinations(people, count) if any_of else [people]):
                        new.append(before + [n for n in [*here, *some] if n not in before])
            answers = new
        if kind == "only":
            answers = [[n for n in PEOPLE if self.fits(n, parts[0], spots, scene)] for spots in self.spots(parts[0])]
        elif kind == "first":
            answers = [[n for n in a if n != "B"][:1] for a in answers]
        elif kind == "one":
            answers = [a[:1] for a in answers]
        elif kind == "once":
            answers = [[TARGET] if a else [] for a in answers]
        elif kind == "shuffle":
            answers = [a if len(a) > 1 else [] for a in answers]
        elif kind == "bosses":
            for side in (0, 1):
                team = {n for n in PEOPLE if self.f[n]["boss"] and self.f[n]["ally"] == side}
                answers = [b for a in answers for b in ([[n for n in a if n != one] for one in team] if team <= set(a) else [a])]
            answers = [[n for n in a if self.f.get(n, {}).get("boss")] for a in answers]
        return answers


# ---- the abilities, which docs/parts.json lists from the code

# What the players do after the ability is used, see ff2_test_effects.sp
HIT, VOICE, WALK, SHOOT, DIE, ATTACK, JUMP, HURT, SWITCH, ARROW, GIVE, BLAST, UBER, JAR = (1 << i for i in range(14))
SLOT = "slot 900"
BOSSES = "B E8"
SAW = "models/props_forest/sawblade_moving.mdl"

# Abilities that hurt, with enough time to see it: that something starts at a player doesn't show that it also hurts them.
# The Heavy (E5) and the Spy (E7) are chosen, who stand far from each other, or the two enemies who look at the boss (E1 and E4).
#   _hurt     who shows "_see", which is being hurt if left out
#   _by       the section, if it isn't the one for the Heavy and the Spy
#   _maybe    who stands close enough to be hit too. Nobody else may be
AT_TWO = {"who": "enemies", "class": "heavy, spy"}
LOOKERS = {"who": "enemies", "looks at boss": "true"}
HURTING = {
    "rage_damage": {"amount": "25"},
    "rage_strike": {"delay": "1", "damage": "100", "radius": "200"},
    "rage_hammer": {"damage": "100", "push": "0"},
    "rage_bombs": {"duration": "1", "speed": "50", "_maybe": "E4"},
    "rage_rocket_ring": {"_by": {"who": "enemies", "class": "spy"}, "count": "60", "spin": "0", "end speed": "200", "_hurt": "E4", "_maybe": "E1 E2 E3 E5 E6 E7 E8"},
    "rage_meteors": {"duration": "4", "distance": "60", "angle": "80", "_maybe": "E4"},
    "rage_projectiles": {"from": "sky", "radius": "30", "steepness": "89", "count": "3", "_maybe": "E4"},
    "rage_projectiles eyes": {},
    "rage_trap": {"model": SAW, "delay": "1", "duration": "4"},
    "rage_ambush": {"duration": "4"},
    "rage_parasite": {"_hurt": "E5"},
    "rage_head_bomb": {"duration": "2", "_hurt": "E5 E7", "_see": "hurts"},
    "rage_tether_bomb": {"duration": "2", "_see": "alive"},
    "rage_firework": {"damage": "0", "speed": "1000"},
    "rage_quake_machine": {"model": SAW, "one": "false", "radius": "200", "duration": "4"},
    "rage_toxic": {"_by": LOOKERS, "radius": "350", "duration": "2", "_see": "hurts"},
    "rage_pumpkins": {"_by": LOOKERS, "_see": "hurts"},
    "rage_star_orb": {"_by": LOOKERS, "_see": "hurts"},
    "rage_light_spear": {"_by": LOOKERS, "_see": "hurts"},
    "rage_spell": {"_by": LOOKERS, "_see": "hurts"},
    "rage_explosive_dance": {"taunt": "false", "distance": "80", "magnitude": "50", "count": "15", "_maybe": "E4"},
    "rage_sentry_buster": {"_hurt": "E4", "_maybe": "E5 E7"},
    "rage_debris": {"duration": "1", "minimum speed": "1", "maximum speed": "50"},
    "rage_abduct": {"distance": "40", "duration": "4"},
    "rage_smite": {"duration": "3"},
    "rage_swallow": {"radius": "3000", "duration": "4", "_maybe": "E1 E4"},
    "rage_drown": {"_scene": "longer"},  # TF2 gives them 12 seconds of air
    "rage_cough": {"interval": "1 ; 1"},
    "rage_beam": {"duration": "1", "_hurt": "E5"},
    "rage_blink_ball": {"_hurt": "E5"},
    "rage_lightning_orb": {"_maybe": "E4"},
    "rage_slow_blast": {},
}
# These have a "damage" too, but not one that hurts the chosen players by itself
NOT_HURTING = {"rage_shield", "rage_time_stop", "rage_mark", "rage_bad_dispensers", "rage_explosive_shots", "special_water"}

# What each ability needs before its effect can be seen. A new ability works without a line here when its effect is easy to
# see. Otherwise the test says so. Settings of the ability, and these:
#   _see      what shows that somebody is affected, as a regular expression for the names that ff2_test_effects.sp writes down
#   _until    only what is seen in the first seconds counts
#   _ground   only for players on the ground
#   _dry      only for players who aren't in water yet
#   _never    who it can't affect, whatever the section says
#   _do       what the players do
#   _scene    how they start
#   _amount   the value of each part, for abilities with a value for each group
#   _before   another ability that everyone gets first
#   _kind     first: only the first one who isn't the boss. one: only the first. once: a slot once if anybody is found
#             bosses: only bosses, and the last one of a team stays
#             buildings and packs: what it chooses
#   _place    also for a spot, without having a setting "where"
#   _ignore   who shows the same when somebody else is affected, such as the boss
#   _same     people who can't be told apart
ABILITIES = {
    "rage_damage": {"_amount": "5.0", "_see": "hurt"},
    "rage_speed": {"_amount": "150.0", "_see": "speed"},
    "rage_launch": {"_amount": "600.0", "_see": "lifted"},
    "rage_gravity": {"_amount": "0.5", "_see": "gravity"},
    "rage_condition": {"_amount": "11 ; 2.0", "_see": "condition 11"},
    "rage_scale": {"_amount": "0.5", "_see": "size"},

    "rage_attack": {"_see": "boss attacks", "_kind": "first", "_place": True},
    "rage_beam": {"delay": "0.05", "damage": "1", "_see": "effect:beam direction", "_kind": "first", "_place": True},
    "rage_blink_ball": {"damage": "1", "_see": "new:.* direction", "_kind": "first", "_place": True},
    "rage_lunge": {"_see": "boss goes", "_kind": "first", "_same": ["E1", "E6", "L"]},
    "rage_teleport_aim": {"_see": "boss comes", "_kind": "first"},
    "rage_target_swap": {"_see": "moved", "_until": 0.2, "_kind": "first", "_ignore": "B"},
    "rage_target_sound": {"_see": "sound:misc/happy_birthday.wav", "_kind": "first"},
    "rage_target_class": {**{c: "900" for c in CLASSES if c}, "_see": SLOT, "_kind": "first"},
    "rage_target_boss": {"character": {"name": "New", "class": "heavy", "health_formula": "3000", "tf_weapon_fists": {"index": "5"}}, "_see": "boss", "_never": BOSSES, "_kind": "first"},
    "rage_target_copy_weapons": {"melee": "false", "tools": "true", "_see": "copied", "_never": BOSSES, "_kind": "first", "_same": ["A2", "E1"]},
    "rage_steal_conditions": {"conditions": "16", "extra": "", "_scene": "steal", "_see": "lost condition", "_kind": "first"},
    "rage_parasite": {"delay": "9", "_see": "new:info_target", "_kind": "one"},
    "rage_check": {"else low": "", "else high": "", "_see": SLOT, "_kind": "once"},
    "rage_target_player": {"_scene": "bosses", "_see": "boss", "_kind": "bosses"},

    "rage_stunsg": {"delay": "0", "_see": "things", "_kind": "buildings"},
    "rage_sentry_level": {"_see": "things", "_kind": "buildings"},
    "rage_sentry_hijack": {"delay": "0.1", "_see": "things", "_never": "B A1 A2 A3", "_kind": "buildings"},
    "rage_sentry_boost": {"level": "3", "_scene": "low", "_see": "things", "_kind": "buildings"},
    "rage_sentry_remove": {"_see": "things", "_kind": "buildings"},
    "rage_bad_dispensers": {"_scene": "dispensers", "_see": "things", "_kind": "buildings"},
    "rage_bad_pickups": {"_see": "things", "_kind": "packs"},

    "rage_strike": {"delay": "0.5", "damage": "5", "radius": "60", "push": "0", "_see": "new:info_target"},
    "rage_hammer": {"_see": "new:info_target", "_ground": True},
    "rage_bombs": {"interval": "0.1", "speed": "10", "damage": "1", "fuse": "0.6", "_until": 0.4, "_see": "stays:tf_projectile_pipe"},
    "rage_projectiles": {"from": "sky", "radius": "0", "height": "150", "speed": "10", "damage": "1", "_see": "stays:tf_projectile_rocket"},
    "rage_projectiles eyes": {"damage": "1", "_see": "new:tf_projectile_rocket direction", "_never": "B"},
    "rage_rocket_ring": {"count": "3", "damage": "1", "speed": "10", "end speed": "10", "_see": "stays:tf_projectile_rocket"},
    "rage_meteors": {"distance": "10", "rate": "40", "damage": "1", "speed": "10", "angle": "89", "_see": "stays:tf_projectile_rocket"},
    "rage_explosive_dance": {"taunt": "false", "distance": "0", "amount": "1", "count": "3", "damage": "1", "magnitude": "1", "radius": "10", "initial": "0", "_until": 0.3, "_see": "effect:TFExplosion|new:env_explosion"},
    "rage_trap": {"model": SAW, "throw": "0", "delay": "9", "_see": "new:prop_dynamic"},
    "rage_quake_machine": {"model": SAW, "one": "false", "damage": "0", "knock chance": "0", "hit damage": "0", "hit push": "0", "_see": "new:prop.*"},
    "rage_debris": {"interval": "0.1", "_until": 0.25, "lifetime": "0.5", "reach": "0", "damage": "1", "minimum speed": "1", "maximum speed": "5", "_see": "new:prop.*|hurt"},
    "rage_abduct": {"count": "15", "interval": "0.05", "distance": "10", "width": "20", "stun": "0", "damage": "0", "kill": "0", "_see": "new:info_particle_system"},
    "rage_spell": {"_see": "ownnew:tf_projectile_spellfireball"},
    "rage_sentry_buster": {"magnitude": "1", "radius": "1", "_see": "condition 57"},
    "rage_sentry": {"_see": "new:obj_sentrygun"},
    "rage_dispenser": {"_see": "new:obj_dispenser"},
    "rage_cloneattack": {"amount": "12", "_scene": "spare", "_see": "arrives"},
    "rage_minions": {"amount": "12", "_scene": "spare", "_see": "arrives"},

    "rage_drunk_walk": {"minimum": "1.7", "_see": "speed"},
    "rage_slap": {"_see": "sound:player/pl_(fallp|p)ain.*"},
    "rage_scramble": {"chance": "1.0", "_do": WALK, "_see": "walks wrong"},
    "rage_reverse": {"_do": WALK, "_see": "walks wrong"},
    "rage_lag": {"interval": "0.3 ; 0.3", "back": "0.25 ; 0.25", "_do": WALK, "_see": "jumped"},
    "rage_charm": {"_scene": "through", "_see": "moved", "_never": "B"},
    "rage_taunt": {"repeat": "0", "_see": "condition 7", "_scene": "slow", "_ground": True, "_dry": True, "_never": "A3 E8"},
    "rage_swallow": {"radius": "3000", "damage": "0", "_see": "moved|condition 66", "_until": 0.3, "_never": "B"},
    "rage_time_stop": {"_see": "frozen", "_never": "B"},
    "rage_drown": {"_see": "water", "_dry": True},
    "rage_prop": {"model": SAW, "_see": "new:prop_dynamic"},
    "rage_shuffle": {"_see": "moved", "_kind": "shuffle"},
    "rage_drop": {"_scene": "fall", "_see": "gravity"},
    "rage_switch_team": {"_see": "team", "_never": "B A1 A2 A3 E8"},

    "rage_overlay": {"path": "debug/yuv", "_see": "overlay"},
    "rage_picture": {"path": "debug/yuv", "_see": "overlay"},
    "rage_tradespam": {"path": "debug/yuv", "count": "0", "_see": "overlay"},
    "rage_model": {"model": "models/player/medic.mdl", "_see": "model|custom"},
    "rage_color": {"color": "255 ; 0 ; 0 ; 255", "_see": "color"},
    "rage_text": {"text": "affected", "dead": "false", "_see": "text"},
    "rage_countdown": {"text": "affected", "end text": "affected", "type": "hud", "_see": "text"},
    "rage_flash": {"duration": "3", "_see": "effect:GlowSprite"},
    "rage_particle": {"particle": "ghost_appearation", "_see": "onnew:info_particle_system"},
    "rage_target_sound everyone": {"everyone": "true", "_see": "sound:misc/happy_birthday.wav"},
    "special_hud_text": {"text": "affected", "_scene": "hover", "_see": "text"},

    "rage_toxic": {"damage": "0", "radius": "1", "_see": "new:info_particle_system"},
    "rage_aura_conditions": {"radius": "1", "_see": "condition 11"},
    "rage_aura_heal": {"amount": "30", "radius": "1", "_see": "healed"},
    "rage_heal": {"amount": "30", "repeat": "0", "_see": "healed"},
    "rage_hits": {"_do": HIT, "_see": SLOT},
    "rage_mirror": {"_do": HIT, "_see": "hurt by self"},
    "rage_shield": {"damage": "0.5", "_do": HURT, "_see": "hit for [1-7]$"},
    "rage_voice": {"_do": VOICE, "_see": SLOT},
    "rage_heartbeat": {"minimum": "5", "maximum": "5", "interval": "0.3", "pause": "0", "_see": "less health"},
    "rage_set_health": {"health": "7", "_see": "less health"},
    "rage_view_kick": {"flash": "true", "interval": "0.3", "_do": ATTACK, "_see": "message:Fade"},
    "rage_cough": {"interval": "0.2 ; 0.2", "radius": "1", "_see": "sound:ambient/voices/cough.*"},
    "rage_smite": {"_see": "new:info_particle_system|hurt by self"},
    "rage_paranoia": {"interval": "0.3 ; 0.3", "_see": "heard:.*([Ss]py).*"},
    "rage_tether_bomb": {"_see": "new:prop_physics"},
    "rage_head_bomb": {"_see": "onnew:prop_dynamic"},
    "rage_firework": {"damage": "0", "_see": "onnew:info_particle_system"},
    "rage_second_life": {"_do": DIE, "_see": "survived", "_never": BOSSES},
    "rage_endless_ammo": {"_scene": "empty", "_see": "ammo", "_never": BOSSES},
    "rage_full_meters": {"_scene": "empty", "_see": "meters", "_until": 0.3, "_never": "B A1 A2 A3 E1 E3 E4 E5 E6 E8"},
    "rage_meters": {**{m: "50" for m in ("uber", "cloak", "charge", "hype", "rage")}, "_scene": "empty", "_see": "meters", "_until": 0.3, "_never": "B A3 E3 E5"},
    "rage_multiply_ammo": {"_see": "ammo", "_never": BOSSES},
    "rage_throwables": {"amount": "20", "_before": {"rage_give_weapon": {"classname": "tf_weapon_jar", "index": "58", "weapon slot": "1", "targets": {"1": {"who": "enemies, allies, boss"}}, "plugin_name": "ff2r_weapon_abilities"}}, "_see": "ammo"},
    "rage_homing_shots": {"delay": "0", "turn": "720", "_do": SHOOT, "_see": "shot turned", "_never": "E6"},
    "rage_traitor_shots": {"delay": "0.1", "_do": SHOOT, "_see": "new:tf_projectile_spellfireball"},
    "rage_heavy_shots": {"_do": SHOOT, "_see": "shot turned"},
    "rage_explosive_shots": {"damage": "0", "_do": ARROW, "_see": "new:info_particle_system"},
    "rage_ambush": {"_see": "new:prop_dynamic"},
    "rage_bat_swarm": {"windup": "0.1 ; 0.1", "_do": VOICE, "_see": "condition 52"},
    "rage_pumpkins": {"count": "1", "space": "20", "interval": "0.1", "fuse": "9", "_see": "new:prop_dynamic"},
    "rage_light_spear": {"_see": "ownnew:tf_projectile_rocket"},
    "rage_star_orb": {"_see": "new:prop_dynamic"},

    "rage_immune": {"conditions": "16", "_do": GIVE, "_see": "stays without"},
    "rage_attributes": {"attributes": "26 ; 50", "_see": "most"},
    "rage_dice": {"_see": SLOT},
    "rage_gaze": {"_until": 0.3, "_see": SLOT, "_never": "B A1 A2 E2 E3 E5 E6 E7 E8"},
    "rage_mark": {"texts": "affected ; affected", "_see": "message:(SayText2|TextMsg)"},
    "rage_command": {"command": "ff2_effect {player}", "end": "", "_see": "command"},
    "rage_target_each": {"_see": SLOT},
    "special_water": {"low": None, "high": None, "interval": "1.5", "damage": "1", "_scene": "everyone wet", "_until": 1.45, "_see": "hurt"},
    "rage_disarm": {"slots": "0 ; 1 ; 2", "_see": "weapons"},
    "rage_block_weapon": {"weapon": "2", "_do": SWITCH, "_see": "can't switch", "_never": BOSSES},
    "rage_ammo": {"primary": "7", "secondary": "7", "metal": "7", "_see": "ammo"},
    "rage_class": {"class": "spy", "_see": "class", "_never": "E7"},
    "rage_weapon_mixup": {"_see": "active", "_never": BOSSES},
    "rage_weapon_cases": {"_see": "weapons", "_never": BOSSES},
}


# The abilities with "only if", and what each player does to set them off. special_stabbed isn't here, because a backstab can't be
# made without a Spy behind the boss. tests/scripting/tests/rounds/ff2_test_only_if.sp does that
TRIGGERS = {
    "special_hit": {"melee": "false", "_do": HURT, "_never": "B A1 A2 A3"},
    "rage_next_hit": {"hits": "99", "melee": "false", "duration": "5", "_do": HURT, "_never": "B A1 A2 A3"},
    "special_airblast": {"_do": BLAST, "_never": "B A1 A2 A3"},
    "special_sense": {"uber": "9999", "cooldown": "0", "_do": UBER, "_never": "B A1 A2 A3"},
    "special_jar": {"radius": "3000", "ally_low": "900", "ally_high": "900", "_do": JAR, "_never": "E6"},
    "special_kill_streak": {"kills": "1", "_do": DIE, "_never": "B A1 A2 A3 E8", "_dead": True},
}
NOT_TRIED = {"special_stabbed"}
SETTINGS = {**ABILITIES, **{name: {"_see": SLOT, **items} for name, items in TRIGGERS.items()},
            **{f"{key} that hurts": {"_see": items.get("_see", "hurt")} for key, items in HURTING.items()}}


def triggers():
    parts = json.loads((REPO / "docs/parts.json").read_text())["parts"]
    return {p["name"]: (p["plugin"], {s["name"]: s for s in p["settings"]}) for p in parts if any(s["name"] == "only if" for s in p["settings"])}


def trigger_cases(known):
    """Every section that is about one player. The numbers of these cases start at 50,000"""
    for name in sorted(known):
        number = 50000 + 100 * sorted(triggers()).index(name)
        plugin, settings = known[name]
        extra = TRIGGERS.get(name, {})
        rng = random.Random(name)
        tries = {k: x for k, x in VARIANTS.items() if len(x["parts"]) == 1 and not {"count", "skip", "order", "keep", "cooldown"} & set(x["parts"][0]) and x["parts"][0].get("around") != "random enemy"}
        for i in range(8):
            part = {k: x for k, x in random_parts(rng, False).items() if k not in ("count", "skip", "order")}
            tries[f"together {i + 1}"] = {"parts": [part], "scene": ""}
        # Enough of them to notice it when the first one becomes the target too early
        tries["around target with more"] = {"parts": [{"around": "target", "distance": "600"}], "scene": ""}
        for variant, what in tries.items():
            number += 1
            part = {"who": "enemies, allies, boss", **what["parts"][0]}
            if extra.get("_dead") and (not set(part) <= {"who", "around", "distance", "min distance", "class", "chance", "forward", "right"} or part.get("around", "boss") not in ("boss", "look")):
                continue    # There isn't more to know about somebody who just died
            passive = name.startswith("special_")
            settings_ = {"low": "900", "high": "900", **{k: x for k, x in extra.items() if k[0] != "_"}}
            yield {"number": number, "ability": name, "key": name, "plugin": plugin, "variant": variant, "boss": f"{name} {number}" if passive else name, "slot": 0 if passive else number - 49000, "parts": [part],
                   "scene": " ".join(x for x in ("trigger", "hover" if what["scene"] == "air" else "", what["scene"]) if x), "do": extra.get("_do", 0), "settings": settings_, "place": False, "kind": "only", "before": {}}


def abilities():
    """Name: plugin, and the names of the settings"""
    parts = json.loads((REPO / "docs/parts.json").read_text())["parts"]
    return {p["name"]: (p["plugin"], {s["name"]: s for s in p["settings"]}) for p in parts if any(s["name"] == "targets" and s["type"] == "targets" for s in p["settings"])}


# ---- what a change can break

SCRIPTING = REPO / "addons/sourcemod/scripting"
QUICK = ["all", "nobody", "who target", "around look", "count", "state ground"]


def included(path, seen):
    """Every file that this one needs"""
    if path in seen or not path.exists():
        return seen
    seen.add(path)
    for name in re.findall(r'^#(?:try)?include [<"]([^>"]+)[>"]', path.read_text(encoding="utf-8", errors="replace"), re.M):
        for other in (SCRIPTING / name, path.parent / name, SCRIPTING / "include" / name, SCRIPTING / f"include/{name}.inc"):
            included(other, seen)
    return seen


def touched(files):
    """The abilities of the plugins that these files are part of, and the sections to try: None for all of them"""
    everything = sorted({*abilities(), *triggers()})
    if any(f.startswith(("tests/effects/", "tests/map/")) or f in ("tests/run.py", "tests/bots.cfg", ".github/workflows/targets.yml", ".github/setup.sh", ".github/optional.sh") for f in files):
        return everything, []
    plugins = {path.stem for path in SCRIPTING.glob("ff2r_*.sp") if included(path, set()) & {REPO / f for f in files}}
    mine = sorted(name for name, (plugin, _) in {**abilities(), **triggers()}.items() if plugin in plugins)
    if mine:
        return mine, []
    return (everything, QUICK) if any(f.startswith("addons/") for f in files) else ([], [])


def settings_of(key, settings):
    own = {}
    for name in settings:
        if name == "duration":
            own[name] = "1.5"
        elif name in ("low", "high"):
            own[name] = "900"
    own.update({k: x for k, x in ABILITIES.get(key, {}).items() if k[0] != "_"})
    own = {k: x for k, x in own.items() if x is not None}
    return own


def missing_hurting():
    """Abilities with a damage that nobody thought about"""
    known = {key.split(" ")[0] for key in HURTING} | NOT_HURTING
    return sorted(name for name, (_, settings) in abilities().items() if {"damage", "magnitude"} & set(settings) and name not in known)


def hurting_cases():
    """One case for each ability that hurts. Their numbers start at 60,000"""
    known = abilities()
    for at, (key, extra) in enumerate(HURTING.items()):
        name = key.split(" ")[0]
        section = dict(extra.get("_by", AT_TWO))
        own = {k: x for k, x in extra.items() if k[0] != "_"}
        if "amount" in own:
            section["amount"] = own.pop("amount")
        yield {"number": 60000 + at, "ability": name, "key": f"{key} that hurts", "plugin": known[name][0], "variant": "hurts", "boss": f"{key} hurts", "slot": 1000, "parts": [section], "scene": extra.get("_scene", "long"),
               "do": 0, "settings": own, "place": False, "kind": "hurts", "before": {}, "hurt": extra.get("_hurt", "E1 E4" if section == LOOKERS else "E5 E7").split(), "maybe": extra.get("_maybe", "").split()}


def make(part, parts, only, variants):
    """The cases of this part. An ability stays together, because its boss has all of its cases"""
    out = []
    number = 0
    known = abilities()
    keys = sorted([*known, *(k for k in ABILITIES if " " in k and k.split(" ")[0] in known)])
    for which, key in enumerate(keys):
        name = key.split(" ")[0]
        plugin, settings = known[name]
        mine = (not only or key in only or name in only) and which % parts == part
        extra = ABILITIES.get(key, {})
        kind = extra.get("_kind", "")
        place = "where" in settings or extra.get("_place", False)
        passive = name.startswith("special_")
        tries = dict(VARIANTS)
        rng = random.Random(key)
        for i in range(RANDOM):
            tries[f"together {i + 1}"] = {"parts": [random_parts(rng, place) for _ in range(1 + (i % 2))], "scene": ""}
        for at, (variant, what) in enumerate(tries.items()):
            number += 1
            if passive and variant.startswith("again"):
                continue
            if not mine or variants and variant not in variants:
                continue
            parts_ = [dict(p, amount=extra["_amount"]) if "_amount" in extra else dict(p) for p in what["parts"]]
            scene = [extra.get("_scene", ""), {"buildings": "build", "packs": "build packs"}.get(kind, ""), "before" if "_before" in extra else "", what["scene"]]
            if passive and variant in ("keep", "cooldown"):     # Who these started with before the test isn't known
                parts_ = [{"count": p["count"], "order": "random"} for p in parts_]
            out.append({"number": number, "ability": name, "key": key, "plugin": plugin, "variant": variant, "boss": f"{key} {number}" if passive else key, "slot": 0 if passive else 1000 + at, "parts": parts_,
                        "scene": " ".join(x for x in scene if x), "do": extra.get("_do", 0), "settings": settings_of(key, settings), "place": place, "kind": kind, "before": extra.get("_before", {})})
    for which, name in enumerate(sorted(triggers())):
        if (not only or name in only) and (which + len(keys)) % parts == part:
            out += [c for c in trigger_cases({name: triggers()[name]}) if name not in NOT_TRIED and (not variants or c["variant"] in variants)]
    out += [c for c in hurting_cases() if c["number"] % parts == part and (not only or c["ability"] in only) and (not variants or c["variant"] in variants)]
    return out


def write(items, depth):
    tab = "\t" * depth
    lines = []
    for key, value in items.items():
        if isinstance(value, dict):
            lines += [f'{tab}"{key}"', tab + "{", *write(value, depth + 1), tab + "}"]
        else:
            lines.append(f'{tab}"{key}"\t"{value}"')
    return lines


def write_bosses(folder, chosen):
    boss = {"class": "heavy", "health_formula": "20000", "ragedamage": "99999", "ragemode": "2", "fversion": "2", "tf_weapon_fists": {"index": "5"}}
    bosses = {"Other": dict(boss, name="Other", **{"class": "soldier"})}
    for case in chosen:
        mine = bosses.setdefault(case["boss"], {**boss, "name": case["boss"], "special_effect_slot": {"slot": "900", "plugin_name": "ff2_test_effects"}, "sound_target": {}})
        mine.update({name: dict(items, slot="950") for name, items in case["before"].items()})
        sections = {str(i): part for i, part in enumerate(case["parts"], 1)}
        own = {"slot": str(case["slot"])} if case["slot"] else {}
        sounds = len(mine["sound_target"]) // 2 + 1
        mine["sound_target"].update({str(sounds): "misc/happy_birthday.wav", f"slot{sounds}": str(case["slot"])})
        mine[f"{case['ability']}_{case['slot']}" if case["slot"] else case["ability"]] = {**own, **case["settings"], **({"only if": case["parts"][0]} if case["kind"] == "only" else {"targets": sections}), "plugin_name": case["plugin"]}
    for name, items in bosses.items():
        (folder / f"{name}.cfg").write_text("\n".join(['"character"', "{", *write(items, 1), "}"]) + "\n")
    return list(bosses)
