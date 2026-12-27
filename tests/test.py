import struct, subprocess, tempfile, os
P=struct.pack; H=os.path.dirname(os.path.abspath(__file__)); EXE=os.path.join(H,'..','re2host')
def build(enc=False):
    pool=bytearray(b"\0"); off={}
    def s(x):
        if x not in off: off[x]=len(pool); pool.extend(x.encode()+b"\0")
        return off[x]
    # name, ns, parent, container, [(method, params, return)], [(field, type)]
    T=[("","",0,0,[],[]),("Object","System",0,0,[("ToString",[],1)],[]),("InputSystem","app.ropeway",1,0,[("update",[],1),("getPad",[4],1)],[("_Pad",4),("_Mode",4)]),
       ("Nested","",2,2,[],[]),("Int32","System",1,0,[],[]),("RuntimeType","System",1,0,[],[])]+[("T%d"%i,"fill",1,0,[],[]) for i in range(1500)]
    M=[("",[],0)];F=[("",0)];ti=ty=b"";by=bytearray(16);me=mi=b"";pa=b"".join(P("<HHII",0,0,0,i) for i in range(6))
    for i,(n,ns,p,d,ms,fs) in enumerate(T):
        m0,f0=(len(M) if ms else 0),(len(F) if fs else 0);M+=ms;F+=fs
        ti+=P("<IIIIBBHIhHHHQQ",s(n),s(ns),0,0,0,0,len(ms),len(fs),0,0,0,0,0,0)
        ty+=P("<QQ4I4I",i|p<<18|d<<36,i<<36,0,0x20,0,0,0,0,m0,f0).ljust(0x50,b"\0")
    for i,(n,ps,r) in enumerate(M):
        me+=P("<QQ",i<<18|len(by)<<38,0); mi+=P("<HhHHI",0,0,0,0,s(n)); by+=P("<HHI",len(ps),0,r)+b"".join(P("<I",x) for x in ps)
    fe=b"".join(P("<Q",i<<18) for i in range(len(F))); fi=b"".join(P("<HHII",0,0,t,s(n)|3<<30) for n,t in F)
    t=0x100; img=bytearray(0x300); img[t:t+8]=b"TDB\0"+P("<I",70)
    for o,v in ((0xC,len(T)),(0x10,len(M)),(0x14,len(F)),(0x18,len(T)),(0x1C,len(F)),(0x20,len(M)),(0x30,6),(0x50,len(pool)),(0x54,len(by))): img[t+o:t+o+4]=P("<I",v)
    for o,b in ((0x60,ty),(0x68,ti),(0x70,me),(0x78,mi),(0x80,fe),(0x88,fi),(0xA8,pa),(0xD0,pool),(0xD8,by)):
        while len(img)%16: img.append(0)
        img[t+o:t+o+8]=P("<Q",len(img)-t); img.extend(b)
    eh=bytearray(64);eh[:4]=b"\x7fELF";eh[0x20:0x28]=P("<Q",64);eh[0x36:0x3A]=P("<HH",56,1)
    sh=bytearray(0x20);sh[:4]=b"\x54\x14\xf5\xee";sh[0x18:0x1A]=P("<H",1)
    return (bytes(sh)+P("<4Q",0x800|(2 if enc else 0),0x1000,len(img),len(img))+bytes(eh)+P("<IIQQQQQQ",1,4,0,0x4000,0,len(img),len(img),16)).ljust(0x1000,b"\0")+img
with tempfile.TemporaryDirectory() as d:
    def run(name,blob,lua,rc,txt):
        open(d+"/e.bin","wb").write(blob); f=lua
        if "\n" in lua: f=d+"/a.lua"; open(f,"w").write(lua)
        r=subprocess.run([EXE,"-n","3","-d",d,"-o",d+"/o.txt",d+"/e.bin",f],capture_output=True,text=True)
        ok=r.returncode==rc and txt in r.stdout; print("OK " if ok else "FAIL",name)
        if not ok: print(r.returncode,r.stdout,r.stderr)
        return ok
    R=[run("full core",build(),H+"/test.lua",0,"ALL GOOD"),run("missing api",build(),"local x = sdk.no_existe\n",1,"sdk.no_existe"),
       run("syntax error",build(),"local = 3\n",1,"FAILED"),run("error in event",build(),"re.on_frame(function() error('boom') end)\n",1,"boom"),
       run("encrypted",build(True),"x=1\n",2,"encrypted"),run("truncated",build()[:0x9000],"x=1\n",2,"ERROR")]
    # console snapshot with vtables pointing at memory that does not exist here
    raw=bytearray(build()[0x1000+0x100:]); u=lambda o:struct.unpack_from("<Q",raw,o)[0]
    for i in range(1,6): raw[u(0x60)+i*0x50+0x48:u(0x60)+i*0x50+0x50]=P("<Q",0x7edc9c000)
    foto=b"RE2VIVA1"+P("<QQQII",0x400000,0x800000,len(raw),0x14230000,1)+bytes(24)+raw
    R.append(run("console snapshot",foto,"local f=sdk.find_type_definition('app.ropeway.InputSystem'):get_field('_Pad')\nassert(f:get_offset_from_base()==0)\n",0,"Console snapshot"))
raise SystemExit(not all(R))
