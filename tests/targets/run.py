"""Scratch: run.py FOLDER new|main|original"""
import pathlib, shutil, subprocess, sys, re
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1]))
import run
HERE = pathlib.Path(__file__).resolve().parent
server, kind = pathlib.Path(sys.argv[1]).resolve(), sys.argv[2]
short = ["SHORT=1"] if kind.endswith("-short") else []
kind = kind.removesuffix("-short")
run.download_game(server)
sm = run.download_sourcemod(server, False)
compiler = sm / "scripting/spcomp64"
def tree(name, source):
    work = server / name
    shutil.rmtree(work, ignore_errors=True)
    shutil.copytree(source, work, ignore=shutil.ignore_patterns(".git", "custom"))
    shutil.rmtree(work / ".github", ignore_errors=True); shutil.copytree(run.REPO / ".github", work / ".github")
    failed = run.download_includes(work)
    if failed: sys.exit(failed)
    return work
def build(work, files, out, extra=()):
    s = work / "addons/sourcemod/scripting"
    for f in files:
        done = subprocess.run([compiler, "-E", "-O2", "-v0", "-i", "include", "-i", ".", "-i", HERE, "-i", compiler.parent / "include", *extra, "-o", out / (pathlib.Path(f).stem + ".smx"), f], cwd=s, capture_output=True, text=True)
        print(f, done.returncode, done.stdout[-1500:] if done.returncode else "", flush=True)
        if done.returncode: sys.exit(1)
source = run.REPO
if kind == "main":
    source = server / "main"; subprocess.run(["git", "clone", "-q", "--depth", "1", "https://github.com/Autismobox-TF2/Freak-Fortress-2-Overtime", source], check=True)
ours = tree("ours", source)
if kind != "main":
    p = ours / "addons/sourcemod/scripting/freak_fortress_2/targets.sp"; t = p.read_text()
    a = "		}\n	}\n	return total;\n}"; assert t.count(a) == 1
    t = t.replace(a, '		}\n	}\n	char said[256]; for(int i; i < total; i++) Format(said, sizeof(said), "%s %d", said, players[i]);\n	PrintToServer("[PICK]%s", said);\n	return total;\n}')
    a = "	return places;\n}"; assert t.count(a) == 1
    t = t.replace(a, '	for(int i; i < places.Length; i++) { Spot s; places.GetArray(i, s); PrintToServer("[PLACE] %d %.0f %.0f %.0f", GetClientOfUserId(s.User), s.Pos[0], s.Pos[1], s.Pos[2]); }\n	return places;\n}')
    p.write_text(t)
plugins = server / "plugins"; shutil.rmtree(plugins, ignore_errors=True); plugins.mkdir()
s = ours / "addons/sourcemod/scripting"
build(ours, sorted(p.name for p in s.glob("ff2r_*_abilities.sp")), plugins)
build(ours, [HERE / "ff2_targets_run.sp"], plugins, short + (["EQUIV=1"] if kind == "new" and not short else ["OLD=1"] if kind == "main" else []))
if kind == "original":
    bat = server / "bat"; subprocess.run(["git", "clone", "-q", "--depth", "1", "https://github.com/Batfoxkid/Freak-Fortress-2-Rewrite", bat], check=True)
    source = bat; theirs = tree("theirs", bat)
    build(theirs, ["freak_fortress_2.sp", "ff2r_default_abilities.sp"], plugins)
else:
    build(ours, ["freak_fortress_2.sp"], plugins)
REPO = run.REPO
tf = server / "tf"
for name in ("translations", "gamedata", "data", "configs"):
    if (source / "addons/sourcemod" / name).is_dir(): shutil.copytree(source / "addons/sourcemod" / name, sm / name, dirs_exist_ok=True)
if (source / "scripts").is_dir(): shutil.copytree(source / "scripts", tf / "scripts", dirs_exist_ok=True)
if kind == "original": shutil.copytree(REPO / "addons/sourcemod/gamedata", sm / "gamedata", dirs_exist_ok=True, copy_function=lambda a, b: b if pathlib.Path(b).exists() else shutil.copy2(a, b))
for p in plugins.iterdir(): shutil.copy(p, sm / "plugins")
bosses = sm / "configs/freak_fortress_2"
shutil.rmtree(bosses, ignore_errors=True); bosses.mkdir(parents=True)
subprocess.run([sys.executable, HERE / "gen.py", REPO / "docs/parts.json", bosses / "targets_all.cfg"], check=True)
(bosses / "targets_special.cfg").write_text('''"character"
{
	"name" "Specials"
	"class" "heavy"
	"fversion" "2"
	"health_formula" "3000"
	"special_hud_text"
	{
		"text" "HELLO"
		"targets"
		{
			"1"
			{
				"who" "enemies"
				"around" "look"
				"distance" "250"
				"order" "random"
				"count" "1"
			}
		}
		"plugin_name" "ff2r_effect_abilities"
	}
	"special_water"
	{
		"interval" "0.5"
		"damage" "100"
		"low" "99"
		"high" "99"
		"targets"
		{
			"1"
			{
				"who" "enemies"
				"around" "look"
				"distance" "250"
			}
		}
		"plugin_name" "ff2r_trigger_abilities"
	}
}
''')
(sm / "data/freak_fortress_2").mkdir(parents=True, exist_ok=True)
(sm / "data/freak_fortress_2/characters.cfg").write_text('"1"\n{\n\t"name"\t"Tests"\n\t"bosses"\n\t{\n\t\t"targets_all"\t""\n\t\t"targets_special"\t""\n\t}\n}\n')
(tf / "cfg/server.cfg").write_text(run.SETTINGS)
shutil.copy(HERE / "arena_bosstest.bsp", tf / "maps")
core = sm / "configs/core.cfg"; core.write_text(re.sub(r'("DisableAutoUpdate"\s+)"no"', r'\1"yes"', core.read_text()))
(sm / "plugins/nextmap.smx").unlink()
(server / "steam_appid.txt").write_text("440\n")
steam = server / ".steam/sdk32"; steam.mkdir(parents=True, exist_ok=True); shutil.copy(server / "bin/steamclient.so", steam)
run.TIMEOUT = 35 * 60
run.MAP = "arena_bosstest"
print("exit", run.run(server, sm))
for log in sorted((sm / "logs").glob("errors_*.log")):
    lines = [re.sub(r"^L [\d/]+ - [\d:]+: ", "", l) for l in log.read_text(errors="replace").splitlines()]
    print("ERRORS", *list(dict.fromkeys(lines))[:80], sep="\n")

case, ids, seen = "", {}, {}
for line in (server / "console.log").read_text(errors="replace").splitlines():
    if line.startswith("[CASE] "): case = line[7:]; seen[case] = []
    elif line.startswith("[WHO]"): ids = {b: a for a, b in (x.split("=") for x in line[5:].split())}
    elif line.startswith("[PICK]") and case: seen[case].append("-".join(ids.get(x, "?" + x) for x in line[6:].split()) or "nobody")
    elif line.startswith("[PLACE]") and case: x = line[7:].split(); seen[case].append("at " + (ids.get(x[0]) or ",".join(x[1:])))
for case, picks in seen.items():
    if picks: print("PICKS", case, "|", "; ".join(list(dict.fromkeys(picks))[:12]), f"({len(picks)})")
