"""Scratch: tries scenes on a server of GitHub. ci.py FOLDER"""
import os, pathlib, re, shutil, subprocess, sys, time
HERE=pathlib.Path(__file__).resolve().parent; sys.path.insert(0,str(HERE.parent)); import run
server=pathlib.Path(sys.argv[1]).resolve(); run.download_game(server); sm=run.download_sourcemod(server,False); spc=sm/"scripting/spcomp64"
work=server/"work"; shutil.rmtree(work,ignore_errors=True); shutil.copytree(run.REPO,work,ignore=shutil.ignore_patterns(".git"))
bad=run.download_includes(work)
if bad: sys.exit(bad)
s=work/"addons/sourcemod/scripting"
for f in ["freak_fortress_2.sp",*sorted(p.name for p in s.glob("ff2r_*_abilities.sp")),HERE/"clip_cam.sp"]:
    out=(HERE if "clip_cam" in str(f) else sm/"plugins")/(pathlib.Path(f).stem+".smx")
    d=subprocess.run([spc,"-E","-O2","-v0","-i","include","-i",".","-i",spc.parent/"include","-o",out,f],cwd=s,capture_output=True,text=True)
    if d.returncode: sys.exit(d.stdout)
tf=server/"tf"; src=run.REPO
for n in ("translations","gamedata","data","configs"):
    if (src/"addons/sourcemod"/n).is_dir(): shutil.copytree(src/"addons/sourcemod"/n,sm/n,dirs_exist_ok=True)
if (src/"scripts").is_dir(): shutil.copytree(src/"scripts",tf/"scripts",dirs_exist_ok=True)
L=sm/"data/freak_fortress_2/characters.cfg"; L.parent.mkdir(parents=True,exist_ok=True)
if not L.exists(): L.write_text('"Freak Fortress 2"\n{\n}\n')
(sm/"configs/freak_fortress_2").mkdir(parents=True,exist_ok=True)
(tf/"cfg/server.cfg").write_text(run.SETTINGS.replace("host_timescale 3","host_timescale 1"))
(sm/"plugins/nextmap.smx").unlink(missing_ok=True); (server/"steam_appid.txt").write_text("440\n")
k=server/".steam/sdk32"; k.mkdir(parents=True,exist_ok=True); shutil.copy(server/"bin/steamclient.so",k)
shutil.copy(HERE.parent/"targets/arena_bosstest.bsp",tf/"maps")
subprocess.run(["docker","network","create","--internal","ff2-film"])
subprocess.run(["docker","run","-d","-it","--name","ff2-film","--network","ff2-film","--security-opt","seccomp=unconfined","--user",f"{os.getuid()}:{os.getgid()}","-e","HOME=/home/container","-e","LD_LIBRARY_PATH=/home/container:/home/container/bin","-v",f"{server}:/home/container","-w","/home/container","--entrypoint","./srcds_linux",run.IMAGE,*"-game tf -console -insecure -nomaster -norestart -port 27015 +ip 0.0.0.0 +sv_lan 1 +tf_allow_server_hibernation 0 +maxplayers 24 +map arena_lumberyard".split()],check=True)
time.sleep(60); env={**os.environ,"FF2_SERVER":"ff2-film"}
sys.path.insert(0,str(HERE)); import scenes
names=[n for n in scenes.SC if n.startswith("targets-") and any(x in n for x in ("wall","visible","farthest","targets-random","half","spot","closest","lowest"))]
subprocess.run(["python3","-u","film.py","25","try",*names],cwd=HERE,env=env)
errors="\n".join(p.read_text(errors="replace") for p in (sm/"logs").glob("errors_*.log")); print("ERRORS",*list(dict.fromkeys(re.sub(r"^L [\d/]+ - [\d:]+: ","",x) for x in errors.splitlines()))[:40],sep="\n")
print(subprocess.run(["docker","logs","--tail","15","ff2-film"],capture_output=True,text=True).stdout[-1500:])
