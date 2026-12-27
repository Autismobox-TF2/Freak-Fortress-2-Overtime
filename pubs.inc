import zlib,struct,sys
def load(f):
    d=open(f,'rb').read(); m,ver,comp,disk,img,sec,st,do=struct.unpack('<IHBIIBII',d[:24])
    return d[:do]+zlib.decompress(d[do:]),sec,st
def pubs(f):
    b,sec,st=load(f); S={}
    for i in range(sec):
        n,o,z=struct.unpack('<III',b[24+12*i:36+12*i]); e=b.index(0,st+n); S[b[st+n:e].decode()]=(o,z)
    o,z=S['.publics']; no=S['.names'][0]
    r=[]
    for i in range(z//8):
        a,n=struct.unpack('<II',b[o+8*i:o+8*i+8]); e=b.index(0,no+n); r.append(b[no+n:e].decode())
    return r

