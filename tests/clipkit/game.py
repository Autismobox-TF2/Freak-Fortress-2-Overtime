"""The console of a test server, for the card clips. Everything that it changes is put back by remove()"""
import os,re,socket,subprocess as S,threading,time,fcntl,sys
C=os.environ['FF2_SERVER']; TF='/home/container/tf'; SM=TF+'/addons/sourcemod'; HERE=os.path.dirname(os.path.abspath(__file__))
class Game:
    def __init__(s):
        s.c=socket.socket(socket.AF_UNIX); s.c.connect('/var/run/docker.sock')
        s.c.sendall(f'POST /containers/{C}/attach?stream=1&stdin=1&stdout=1 HTTP/1.1\r\nHost: d\r\nUpgrade: tcp\r\nConnection: Upgrade\r\nContent-Length: 0\r\n\r\n'.encode())
        s.out=''; threading.Thread(target=s.read,daemon=True).start(); time.sleep(.7); s.n=0
    def read(s):
        while True:
            d=s.c.recv(65536)
            if not d: return
            s.out=(s.out+d.decode('utf8','replace').replace('\r',''))[-200000:]
    def do(s,*a):
        for x in a: s.c.sendall((x+'\n').encode()); time.sleep(.02)
    def ask(s,cmd,until,limit=10):
        at=len(s.out); s.out+=f'\n@@{s.n}\n'; mark=f'@@{s.n}\n'; s.n+=1; s.do(cmd); end=time.time()+limit
        while time.time()<end:
            o=s.out.split(mark,1)[-1]
            if re.search(until,o): time.sleep(.05); return s.out.split(mark,1)[-1]
            time.sleep(.03)
        raise TimeoutError(cmd+': '+s.out[-300:].replace('\n',' / '))
    def sh(s,cmd,data=None): return S.run(['docker','exec','-i',C,'sh','-c',cmd],input=data,capture_output=True).stdout.decode('utf8','replace')
    def put(s,src,dst): S.run(['docker','exec','-i',C,'sh','-c',f"cat > '{dst}'"],stdin=open(src,'rb'),check=True)
    def lock(s): s.l=open(f'/tmp/boss-test-{C[:8]}.lock','a'); fcntl.flock(s.l,fcntl.LOCK_EX|fcntl.LOCK_NB)
    def state(s):
        o=s.ask('clip_state',r'CLIP state.*;\n'); time.sleep(.1); m=re.search(r'round=(\d+) human=(\d+) team=(-?\d+) boss=(\d+) blue=(\d+) name=(.*);',o); s.last=s.out.rsplit('CLIP state',1)[-1]; return dict(zip(('round','human','team','boss','blue'),map(int,m.groups()[:5])),name=m[6])
    def humans(s): return int(re.search(r'players : (\d+) humans',s.ask('status',r'players : \d+ humans'))[1])
    def install(s,bosses={}):
        if s.humans(): sys.exit('somebody is on the server')
        L=SM+'/data/freak_fortress_2/characters.cfg'
        s.put(HERE+'/clip_cam.smx',SM+'/plugins/clip_cam.smx'); s.sh(f'rm -f {SM}/data/clip_request.txt')
        if bosses:
            s.sh(f'test -e {L}.before_clips || cp {L} {L}.before_clips; rm -f {SM}/configs/freak_fortress_2/clip_*.cfg')
            for n,t in bosses.items(): s.sh(f"cat > {SM}/configs/freak_fortress_2/{n}.cfg",t.encode())
            s.sh(f'cat > {L}',('"Freak Fortress 2"\n{\n'+''.join(f'\t"{n}"\t""\n' for n in bosses)+'}\n').encode())
        s.do('sm plugins unload clip_cam','sm plugins load clip_cam'); time.sleep(1.5)
    def remove(s):
        L=SM+'/data/freak_fortress_2/characters.cfg'
        s.do('sm plugins unload clip_cam','sv_cheats 0','tf_bot_kick all','bot_kick all'); s.sh(f'rm -f {SM}/plugins/clip_cam.smx {SM}/data/clip_request.txt; rm -f {SM}/configs/freak_fortress_2/clip_*.cfg; test -e {L}.before_clips && mv {L}.before_clips {L}')
        s.do('changelevel arena_bosstest'); time.sleep(8); print('put back',flush=True)
    def map(s,m,bots=10):
        s.do('sv_cheats 1','tf_allow_server_hibernation 0',f'changelevel {m}'); time.sleep(9); s.ask('status',r'map +: '+m,60)
        s.do('sv_cheats 1','tf_allow_server_hibernation 0','mp_timelimit 0','mp_maxrounds 0','mp_winlimit 0','mp_idlemaxtime 0','mp_idledealmethod 0','tf_bot_quota 0','mp_autoteambalance 0','mp_teams_unbalance_limit 0','tf_arena_preround_time 3','mp_bonusroundtime 3','mp_waitingforplayers_cancel 1'); time.sleep(1)
        for i in range(bots): s.do(f"bot -team {'blue' if not i else 'red'} -class {'soldier' if not i else 'heavyweapons'}"); time.sleep(.15)
        if bots: s.do('mp_waitingforplayers_cancel 1')
        s.do('sv_cheats 0')
