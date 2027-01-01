"""Scratch: run.py FOLDER new|main|original"""
import pathlib, shutil, subprocess, sys, re
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1]))
import run
HERE = pathlib.Path(__file__).resolve().parent
server, kind = pathlib.Path(sys.argv[1]).resolve(), sys.argv[2]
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
plugins = server / "plugins"; shutil.rmtree(plugins, ignore_errors=True); plugins.mkdir()
s = ours / "addons/sourcemod/scripting"
build(ours, sorted(p.name for p in s.glob("ff2r_*_abilities.sp")), plugins)
build(ours, [HERE / "ff2_targets_run.sp"], plugins, [])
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
shutil.copy(HERE / "targets_all.cfg", bosses)
(sm / "data/freak_fortress_2").mkdir(parents=True, exist_ok=True)
(sm / "data/freak_fortress_2/characters.cfg").write_text('"1"\n{\n\t"name"\t"Tests"\n\t"bosses"\n\t{\n\t\t"targets_all"\t""\n\t}\n}\n')
(tf / "cfg/server.cfg").write_text(run.SETTINGS)
shutil.copy(HERE / "arena_bosstest.bsp", tf / "maps")
core = sm / "configs/core.cfg"; core.write_text(re.sub(r'("DisableAutoUpdate"\s+)"no"', r'\1"yes"', core.read_text()))
(sm / "plugins/nextmap.smx").unlink()
(server / "steam_appid.txt").write_text("440\n")
steam = server / ".steam/sdk32"; steam.mkdir(parents=True, exist_ok=True); shutil.copy(server / "bin/steamclient.so", steam)
run.TIMEOUT = 10 * 60
run.MAP = "arena_bosstest"
print("exit", run.run(server, sm))
for log in sorted((sm / "logs").glob("errors_*.log")):
    lines = [re.sub(r"^L [\d/]+ - [\d:]+: ", "", l) for l in log.read_text(errors="replace").splitlines()]
    print("ERRORS", *list(dict.fromkeys(lines))[:80], sep="\n")
