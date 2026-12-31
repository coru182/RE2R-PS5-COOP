import subprocess, tempfile, shutil, os
H=os.path.dirname(os.path.abspath(__file__)); ok=True
real=bool(os.environ.get("EBOOT"))
with tempfile.TemporaryDirectory() as d:
    os.mkdir(d+'/mod')
    if real: shutil.copy(os.environ["OUT"]+"/wrappers.bin",d)
    mod=d+'/mod/re2coop_main.lua'
    open(mod,'w').write("""-- st.MOD_VERSION = "1.6.1"
assert(os.date('!%Y-%m-%d %H:%M:%S %a %b %j', 951827696) == '2000-02-29 12:34:56 Tue Feb 060')
assert(os.time({year=2026, month=12, day=27, hour=18}) == 1798394400)
assert(os.date('*t', 0).year == 1970) log.info('test mod')
""")
    # without the real eboot the simulated TDB is empty: the core must run Lua, report it and stop by itself
    for m,rc,txt in (("ok",6 if real else 5,"ran without errors" if real else "Lua is running inside the game"),("nomem",3,"has no free memory"),("lowmem",5,"16 MB: yes"),
                     ("other",1,"this version of RE2 is not supported"),("othergame",1,"the open game (PPSA00001)"),("closed",1,"RE2 is not open"),("dirty",1,"already loaded"),("nofunc",1,"missing 'strtod'")):
        r=subprocess.run([H+"/../re2lua_pc"],env={**os.environ,"MODE":m,"OUT":d},capture_output=True,text=True)
        g=r.returncode==rc and txt in r.stdout; ok&=g; print("OK " if g else "FAIL","lua:",m)
        if not g or (real and m=="ok"): print(r.returncode,r.stdout,r.stderr)
    if not real:
        for m,rc,txt in (("ok",5,"build with 80240 types"),("other",1,"this version of RE2 is not supported"),("dirty",1,"already loaded")):
            r=subprocess.run([H+"/../re2lua_pc"],env={**os.environ,"MODE":m,"OUT":d,"BUILD":"1"},capture_output=True,text=True)
            g=r.returncode==rc and txt in r.stdout; ok&=g; print("OK " if g else "FAIL","lua: second build,",m)
            if not g: print(r.returncode,r.stdout,r.stderr)
    for m,src,txt in (("old mod",'st.MOD_VERSION = "1.6.0"\n',"the one installed is 1.6.0"),("unknown mod","local x\n","the one installed is unknown"),("no main",None,"re2coop_main.lua is missing")):
        os.remove(mod) if src is None else open(mod,'w').write(src)
        if src is None: open(d+'/mod/re2coop_check.lua','w').write("local x\n")
        r=subprocess.run([H+"/../re2lua_pc"],env={**os.environ,"MODE":"ok","OUT":d},capture_output=True,text=True)
        g=r.returncode==1 and txt in r.stdout and "step 1" not in r.stdout; ok&=g; print("OK " if g else "FAIL","lua:",m)
        if not g: print(r.returncode,r.stdout,r.stderr)
    # on-screen messages: the version comes from one place, and the option in the co-op menu leaves only the problems
    ver=dict(l.split('"')[:2] for l in open(H+"/../core/version.h") if l.startswith("#define") and '"' in l and "VERSION" not in l)
    rel,num=ver["#define RELEASE "],ver["#define BUILD "]
    top=open(H+"/../CHANGELOG.md").read().split("\n## ")[1]
    g=top.split("\n")[0]==num and rel in top; ok&=g; print("OK " if g else "FAIL","lua: version in the changelog")
    os.makedirs(d+"/datos",exist_ok=True)
    def shown(cfg,src='-- st.MOD_VERSION = "1.6.1"\n'):
        open(mod,'w').write(src)
        open(d+"/datos/re2coop_hunk_config.json",'w').write(cfg)
        r=subprocess.run([H+"/../re2lua_pc"],env={**os.environ,"MODE":"ok" if src.count("\n")>1 else "closed","OUT":d},capture_output=True,text=True)
        return [l[9:] for l in r.stdout.split("\n") if l.startswith("[notify] ")]
    hello,closed="re2lua %s, build %s: starting."%(rel,num),"re2lua %s: RE2 is not open."%rel
    for name,cfg,first in (("on",'{\n    "ps5_debug": true\n}',True),("off",'{\n    "p2_model": "hunk",\n    "ps5_debug": false\n}',False),("not chosen yet",'{"split": false}',True)):
        n=shown(cfg)
        g=[l for l in n if l.startswith(hello)]==n[:1]*first and n[-1].startswith(closed) and len(n)==1+first
        ok&=g; print("OK " if g else "FAIL","lua: messages",name)
        if not g: print(n)
    if real:
        src='-- st.MOD_VERSION = "1.6.1"\n'+"".join("log.info(%r)\n"%l for l in ("[re2coop] Ready. Press Start + Back on controller 2 to spawn HUNK.","[re2coop] Loading HUNK...","[re2coop] other","@one","@!two",
            "@MESSAGES off","[re2coop] Loading HUNK...","@three","@!four","[re2coop] HUNK could not be created here","@MESSAGES off","@MESSAGES on","@five"))
        n=[l.split(": ",1)[1] for l in shown('{}',src)]
        want=["Loading HUNK...","one","two","four","HUNK could not be created here","debug messages are on.","five"]
        g=[l for l in n if l in want or l in ("other","three")]==want; ok&=g; print("OK " if g else "FAIL","lua: messages while playing")
        if not g: print(n)
raise SystemExit(not ok)
