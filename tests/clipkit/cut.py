"""cut.py FILM REEL.json OUT : cuts one long recording at the magenta screens, and makes a small video of every scene"""
import subprocess as S,sys,json,os,numpy as np
film,reel,out=sys.argv[1:4]; reel=json.load(open(reel)); os.makedirs(out,exist_ok=True); F=30
raw=S.run(['ffmpeg','-v','error','-i',film,'-vf',f'fps={F},scale=16:9','-f','rawvideo','-pix_fmt','rgb24','-'],capture_output=True).stdout
a=np.frombuffer(raw,np.uint8).reshape(-1,144,3).astype(int); m=((a[:,:,0]>140)&(a[:,:,1]<80)&(a[:,:,2]>140)).mean(1)>.8
parts=[];i=0
while i<len(m):
    if m[i]: i+=1; continue
    j=i
    while j<len(m) and not m[j]: j+=1
    if i and j<len(m): parts.append((i/F,(j-i)/F))   # between two magenta screens
    i=j
print(len(reel),'expected',[(n,l) for n,l in reel][:40]); print(len(parts),'found',[(round(s,2),round(l,2)) for s,l in parts])
# The first ones may be from before the first scene: match by length
k=0
for n,l in reel:
    while k<len(parts) and abs(parts[k][1]-l)>.8: k+=1
    if k>=len(parts): print('MISSING',n); break
    s,d=parts[k]; k+=1; f=os.path.join(out,n.replace(' ','_')+'.webm')
    S.run(['ffmpeg','-v','error','-y','-ss',str(s+.1),'-i',film,'-t',str(d-.2),'-an','-vf',r'crop=iw:trunc(iw*256/960)*2,scale=480:256:flags=lanczos,fps=25','-c:v','libvpx-vp9','-crf','34','-b:v','0','-row-mt','1','-pix_fmt','yuv420p',f],check=True); print(f,os.path.getsize(f)//1024,'KB')
