"""The bosses for the run: every ability that has "targets", with the new section and with older settings."""
import json, sys
GROUPS = ["boss", "target", "enemies", "allies", "aimed enemy", "nearest enemy", "random enemy"]
AMOUNT = {"rage_damage": "25.0", "rage_speed": "150.0", "rage_launch": "600.0", "rage_gravity": "0.5", "rage_condition": "30 ; 8.0", "rage_scale": "0.5"}
EXTRA = {"rage_model": {"model": "models/player/heavy.mdl"}, "rage_skin": {"skin": "1"}, "rage_disarm": {"slots": "0 ; 1"}, "rage_ammo": {"primary": "7", "secondary": "7", "metal": "7"},
         "rage_prop": {"model": "models/props_forest/sawblade_moving.mdl"}, "rage_give_weapon": {}, "rage_quake_machine": {"model": "models/props_forest/sawblade_moving.mdl", "one": "false"},
         "rage_projectiles": {"from": "sky", "radius": "30", "count": "3"}, "rage_strike": {"count": "1"}, "rage_attributes": {"attributes": "26 ; 50"}, "rage_class": {"class": "scout"}, "rage_taunt": {"repeat": "0"},
         "rage_damage": {"share": "1.0", "repeat": "0"}, "rage_heal": {"amount": "-0.1", "repeat": "0"}, "rage_dice": {"low": "9000", "high": "9001"}, "rage_command": {"command": "", "as player": "false"}, "rage_sentry": {"speed": "0"}, "rage_steal_conditions": {"conditions": "30"},
         "rage_trap": {"throw": "0"}, "rage_tradespam": {"path": "debug/yuv", "count": "0"}, "rage_block_weapon": {"weapon": "2"}, "rage_time_stop": {"conditions": ""}, "rage_switch_team": {"uber": "0"}, "rage_lunge": {"upward": "0"}}

def write(items, depth):
    tab = "\t" * depth; out = []
    for key, value in items.items():
        if isinstance(value, dict): out += [f'{tab}"{key}"', tab + "{", *write(value, depth + 1), tab + "}"]
        else: out.append(f'{tab}"{key}"\t"{value}"')
    return out

def main(parts, out, minimal):
    boss = {"name": "Targets", "class": "soldier", "health_formula": "20000", "ragedamage": "99999", "ragemode": "2", "fversion": "2",
            "tf_weapon_shovel": {"index": "6"}}
    slot = 1000
    for part in json.load(open(parts))["parts"]:
        names = [s["name"] for s in part["settings"]]
        if "targets" not in names or part["name"].startswith("special"): continue
        name = part["name"]
        place = "where" in names
        plain = {}
        for s in part["settings"]:
            if s["name"] in GROUPS + ["targets", "distance", "angle", "where", "where distance", "slot", "plugin_name", "low", "high"] or s.get("old") or "settings" in s and s["settings"]: continue
            if s.get("example"): plain[s["name"]] = s["example"]
        plain.update(EXTRA.get(name, {}))
        if name == "rage_damage": plain["falloff"] = "0.0"
        amount = AMOUNT.get(name)
        on = amount or "true"
        give = {"amount": amount} if amount else {}
        variants = {
            "a": {"where": "look"} if place else {g: on for g in GROUPS if g in names and g in ("target", "aimed enemy", "nearest enemy")} | {g: "" if amount else "false" for g in ("boss", "enemies", "allies") if g in names},
            "b": {"where": "enemies", "where distance": "500"} if place else {g: on for g in GROUPS if g in names and g in ("boss", "enemies", "allies")} | {"distance": "500"},
            "t": {"targets": {"1": {"who": "spot" if place else "enemies", "around": "look", "distance": "250", **give}}},
            "u": {"targets": {"1": {"who": "enemies", "around": "look", "distance": "400", "count": "2", "order": "closest", **give}, "2": {"who": "enemies, allies", "count": "1", "order": "farthest", **give}}},
        }
        for key, settings in variants.items():
            slot += 1
            boss[f"{name}_{key}"] = {"slot": str(slot), **plain, **settings, "plugin_name": part["plugin"]}
    open(out, "w").write("\n".join(['"character"', "{", *write(boss, 1), "}"]) + "\n")
main(sys.argv[1], sys.argv[2], False)
