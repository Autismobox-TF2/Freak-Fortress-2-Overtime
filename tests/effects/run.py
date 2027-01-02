"""Uses every ability that has "targets" with every kind of target and every condition, and checks who was really affected.

Usage: python3 tests/effects/run.py FOLDER [--since origin/main] [--only ABILITY] [--variants all,nobody] [--part 1/8] [--keep FILE]

FOLDER    the same one as for tests/run.py
--since   only the abilities of the plugins that changed since this commit
--only    only these abilities, with a comma between them
--variants  only these sections, which are the names of VARIANTS in cases.py
--part    one of several parts, to spread them over servers
--keep    a file for everything that was seen
See tests/README.md
"""
import argparse
import json
import math
import pathlib
import shutil
import subprocess
import sys

HERE = pathlib.Path(__file__).resolve().parent
sys.path[:0] = [str(HERE.parent), str(HERE)]
import cases  # noqa: E402
import check  # noqa: E402
import run  # noqa: E402


def build(server, sm):
    plugins = run.compile_plugins(server / "build", sm / "scripting/spcomp64")
    for name in ("freak_fortress_2", "ff2_test_abilities"):
        (plugins / f"{name}.smx").unlink()
    scripting = server / "build/addons/sourcemod/scripting"
    # Texts are never sent to bots, so this copy doesn't look at that
    effects = scripting / "ff2r_effect_abilities.sp"
    code = effects.read_text()
    bots = "ConfigData cfg, const char[] setting = \"text\", const char[] usualType = \"hud\", int seconds = 0, float stay = 5.0)\n{\n\tif(IsFakeClient(target))\n\t\treturn;\n"
    if bots not in code:
        sys.exit("ShowText in ff2r_effect_abilities.sp has changed, and the texts can't be tested like this")
    effects.write_text(code.replace(bots, bots.split("\tif")[0]))
    for source in (scripting / "freak_fortress_2.sp", effects, HERE / "ff2_test_effects.sp"):
        done = subprocess.run([sm / "scripting/spcomp64", "-E", "-O2", "-v0", "-i", "include", "-i", ".", "-i", sm / "scripting/include", "-o", plugins / f"{source.stem}.smx", source], cwd=scripting, capture_output=True, text=True)
        if done.returncode:
            sys.exit(done.stdout)
    return plugins


def play(server, sm, chosen):
    """One line for each case, in the order of the bosses"""
    bosses = sm / "configs/freak_fortress_2"
    shutil.rmtree(bosses)
    bosses.mkdir()
    names = cases.write_bosses(bosses, chosen)
    (sm / "data/freak_fortress_2/characters.cfg").write_text('"1"\n{\n\t"name"\t"Tests"\n\t"bosses"\n\t{\n' + "".join(f'\t\t"{n}"\t""\n' for n in names) + "\t}\n}\n")
    (sm / "data/ff2_effects.txt").write_text("".join("\t".join(str(x) for x in (c["number"], c["boss"], c["slot"], c["scene"] or "-", c["do"])) + "\n" for c in chosen))
    shutil.copy(HERE.parent / "map/arena_bosstest.bsp", server / "tf/maps")
    (server / "tf/cfg/server.cfg").write_text(run.SETTINGS.replace("host_timescale 3", "host_timescale 6"))
    run.MAP = "arena_bosstest"
    run.TIMEOUT = 60 * 60
    code = run.run(server, sm)
    log = sm / "logs/ff2_effects.log"
    errors = [line for path in sorted((sm / "logs").glob("errors_*.log")) for line in path.read_text(errors="replace").splitlines()]
    return code, log.read_text(errors="replace").splitlines() if log.exists() else [], errors


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("folder", type=pathlib.Path)
    parser.add_argument("--part", default="1/1")
    parser.add_argument("--only", default="")
    parser.add_argument("--variants", default="")
    parser.add_argument("--keep", type=pathlib.Path)
    parser.add_argument("--since")
    parser.add_argument("--plan", action="store_true", help=argparse.SUPPRESS)  # Only says how many parts there are, for GitHub
    options = parser.parse_args()
    server = options.folder.resolve()

    missing = cases.missing_variants()
    if missing:
        sys.exit("No case in tests/effects/cases.py has these: " + ", ".join(missing))
    missing = cases.missing_hurting()
    if missing:
        sys.exit("Say in HURTING or NOT_HURTING in tests/effects/cases.py if these hurt the players they choose: " + ", ".join(missing))
    part, parts = (int(x) for x in options.part.split("/"))
    only, variants = (x.split(",") if x else [] for x in (options.only, options.variants))
    if options.since:
        files = subprocess.run(["git", "diff", "--name-only", options.since, "HEAD"], cwd=cases.REPO, capture_output=True, text=True, check=True).stdout.splitlines()
        only, variants = cases.touched(files)
    chosen = cases.make(part - 1, parts, only, variants) if only or not options.since else []
    if options.plan:
        count = min(10, math.ceil(len(chosen) / 900))
        print(f"parts={json.dumps([f'{i + 1}/{count}' for i in range(count)])}")
        return
    print(len(chosen), "cases", flush=True)
    if not chosen:
        return

    run.download_game(server)
    sm = run.download_sourcemod(server, False)
    plugins = build(server, sm)
    run.install(server, sm, plugins)
    code, lines, errors = play(server, sm, chosen)
    if options.keep:
        options.keep.write_text("\n".join(lines))
    sys.exit(0 if check.report(chosen, lines, errors, code, server) else 1)


if __name__ == "__main__":
    main()
