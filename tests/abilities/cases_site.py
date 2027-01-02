"""Abilities that had no case yet, for the test of what the boss creator site exports"""
from cases import case, passive
hp = lambda c, p, t: c.num(p, "hp", t) or 0
lost = lambda c, p, t: hp(c, p, -0.03) - hp(c, p, t)
V = "at_do {b} voicemenu 0 0"
case("rage_hammer", {"enemies": "false", "target": "true", "damage": "500", "radius": "60", "push": "500", "push distance": "500"}, lambda c: (c.between("the target loses", lost(c, c.e[0], 2.8), 450, 550), c.ok(lost(c, c.e[3], 2.8) < 5, "not who is far away"), c.ok(max(c.speed(c.e[1], 0, 2.8), c.up(c.e[1], 0, 2.8)) > 150, f"pushes who is near ({c.speed(c.e[1], 0, 2.8):.0f})")), wait=3, pre=["px_target {b} {e0}", "wait 0.1"])
case("rage_slap", {"enemies": "false", "nearest enemy": "true"}, lambda c: (c.ok(max(c.speed(c.e[0], 0, 0.6), c.up(c.e[0], 0, 0.6)) > 100, f"thrown {c.speed(c.e[0], 0, 0.6):.0f} {c.up(c.e[0], 0, 0.6):.0f}"), c.ok(c.speed(c.e[2], 0, 0.6) < 30, "not others")), wait=1)
case("rage_slap", {"enemies": "true", "distance": "400"}, lambda c: (c.ok(max(c.speed(c.e[1], 0, 0.6), c.up(c.e[1], 0, 0.6)) > 100, "near ones"), c.ok(c.speed(c.e[4], 0, 0.6) < 30, "not far ones")), wait=1)
def gone(c):
    before, after = c.info(start=-3, end=0, name="obj_sentrygun"), c.info(start=0.3, name="obj_sentrygun")
    c.ok(bool(before), "a Sentry gun stands"); c.ok(not after, "and is gone")
for b in ("false", "true"):
    case("rage_sentry_remove", {"break": b}, gone, do=["at_sentry {b} 90", "wait 0.6", "px_info", "wait 0.3", "slot", "wait 0.6", "px_info", "wait 0.3"], stage="1300 1400")
case("rage_countdown", {"text": "UNTIL %d", "end text": "NOWEND", "duration": "3", "type": "center"}, lambda c: [c.ok(any(w in t for t in c.texts()), w) for w in ("UNTIL 2", "UNTIL 1", "NOWEND")], wait=3.8)
case("rage_countdown", {"text": "HUD %d", "duration": "3", "type": "hud", "x": "0.3", "y": "0.4", "enemies": "false", "boss": "true"}, lambda c: (c.ok(any("HUD 1" in t for t in c.texts()), "the text"), c.ok(c.text_at("HUD", 0.3, 0.4), "at its place")), wait=3.4)
case("rage_flash", {"duration": "2.5"}, lambda c: c.log.append(f"entities {[r.get('class') or r for r in c.new()][:6]} beams {c.beams()[:3]} effects {c.effects()[:4]}"), wait=3)
case("rage_next_voice", {"calls": "1", "duration": "4", "low": "901", "high": "902"}, lambda c: (c.started(901, 902), c.eq("times", len([s for _, s in c.slots() if s == 901]), 1, 0)), do=["slot", "wait 0.3", V, "wait 1.5", V, "wait 0.5"])
case("rage_next_voice", {"calls": "2", "duration": "1", "low": "903"}, lambda c: c.not_started(903), do=["slot", "wait 1.4", V, "wait 0.5"])
case("rage_sentry_buster", {"magnitude": "200", "radius": "300"}, lambda c: (c.ok(bool(c.dmg(c.e[0], by=False)), f"hurts who is near {c.dmg(c.e[0], by=False)[:2]}"), c.ok(not c.dmg(c.e[5], by=False), "not who is far away")), wait=5)
passive("special_minion_master", {}, lambda c: c.log.append("NOT MEASURED: only that it loads"), do=["go", "wait 2"])
passive("special_danmaku_waves", {}, lambda c: c.log.append("NOT MEASURED: only that it loads"), do=["go", "wait 2"])
passive("special_respawn", {"lives": "3", "delay": "3", "needs teammate": "true"}, lambda c: c.ok(bool(c.tr.find("WIN", c.t, c.end)), "the round ends when everyone is dead"), do=["go", "px_killall {b}", "wait 1.5"], ends_round=True)
passive("special_respawn", {"lives": "3", "delay": "3", "needs teammate": "false"}, lambda c: (c.ok(not c.tr.find("WIN", c.t, c.end), "the round goes on when everyone is dead"), c.ok(c.at(c.e[0], "alive", 4.2) == "1", "comes back")), do=["go", "px_killall {b}", "wait 4.5"], ends_round=True)
from cases_cards import LOOK
from cases_minion import MIN
AIM = {"target": "false", "aimed enemy": "true"}
case("rage_target_boss", {**AIM, "minion": "false", "character": {**MIN, "name": "Second Boss"}}, lambda c: (c.ok(c.at(c.e[2], "boss", 0.8) == "Second Boss", f"the aimed enemy is now {c.at(c.e[2], 'boss', 0.8)}"), c.ok(c.at(c.e[0], "boss", 0.8) != "Second Boss", "not others")), wait=1, **LOOK(2))
case("rage_target_copy_weapons", {**AIM, "melee": "false", "class": "true"}, lambda c: c.ok(c.at(c.b, "class", 0.6) == c.at(c.e[2], "class", 0.6) and "shotgun" in (c.at(c.b, "weapons", 0.6) or "") + (c.at(c.e[2], "weapons", 0.6) or ""), f"has {c.at(c.b, 'weapons', 0.6)} of {c.at(c.e[2], 'weapons', 0.6)}"), wait=1, **LOOK(2))
case("rage_steal_conditions", {**AIM, "conditions": "30", "duration": "1.0"}, lambda c: (c.eq_cond(c.b, 30, 1.0, 0.2), c.ok("30" not in (c.at(c.e[2], "cond", 0.3) or "").split(","), "taken from the aimed enemy")), wait=1.6, pre=LOOK(2)["pre"] + ["at_cond {e2} 30 20", "wait 0.1"], post=LOOK(2).get("post", []))
case("rage_target_sound", {**AIM, "count": "2"}, lambda c: c.ok(any("explode1" in e.rest and int(e.rest.split()[0]) == c.e[2] for e in c.tr.find("SOUND", c.t - 0.05, c.end)), "sound from the aimed enemy"), wait=0.6, boss_kind="sounds", **LOOK(2))
case("rage_speed", {"boss": "", "enemies": "", "nearest enemy": "100", "distance": "1000", "duration": "1.5"}, lambda c: (c.eq("speed of the nearest", c.speed(c.e[0], 0.5, 1.0), 100, 20), c.ok(c.speed(c.e[1], 0.5, 1.0) > 150, "others walk normally")), do=["slot", "at_press {e0} 8 1.2 0", "at_press {e1} 8 1.2 0", "wait 1.8"], stage="700 900")
case("rage_target_sound", {"count": "2"}, lambda c: c.ok(any("explode1" in e.rest and int(e.rest.split()[0]) == c.e[1] for e in c.tr.find("SOUND", c.t - 0.05, c.end)), "sound from the target"), wait=0.6, pre=["px_target {b} {e1}"], boss_kind="sounds", uncertain="one or two at once can't be told apart in the record")
case("rage_target_sound", {"count": "2"}, lambda c: c.ok(any("explode1" in e.rest and int(e.rest.split()[0]) == c.e[1] for e in c.tr.find("SOUND", c.t - 0.05, c.end)), "sound from the target"), wait=0.6, pre=["px_target {b} {e1}"], boss_kind="sounds", uncertain="one or two at once can't be told apart in the record")
case("rage_target_sound", {"count": "2"}, lambda c: c.ok(any("explode1" in e.rest and int(e.rest.split()[0]) == c.e[1] for e in c.tr.find("SOUND", c.t - 0.05, c.end)), "sound from the target"), wait=0.6, pre=["px_target {b} {e1}"], boss_kind="sounds", uncertain="one or two at once can't be told apart in the record")
case("rage_target_sound", {"count": "2"}, lambda c: c.ok(any("explode1" in e.rest and int(e.rest.split()[0]) == c.e[1] for e in c.tr.find("SOUND", c.t - 0.05, c.end)), "sound from the target"), wait=0.6, pre=["px_target {b} {e1}"], boss_kind="sounds", uncertain="one or two at once can't be told apart in the record")
