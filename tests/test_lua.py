import subprocess, tempfile, os
H=os.path.dirname(os.path.abspath(__file__)); ok=True
real=bool(os.environ.get("EBOOT"))
with tempfile.TemporaryDirectory() as d:
    os.mkdir(d+'/mod')
    mod=d+'/mod/re2coop_main.lua'
    open(mod,'w').write("""-- st.MOD_VERSION = "1.6.1"
assert(os.date('!%Y-%m-%d %H:%M:%S %a %b %j', 951827696) == '2000-02-29 12:34:56 Tue Feb 060')
assert(os.time({year=2026, month=12, day=27, hour=18}) == 1798394400)
assert(os.date('*t', 0).year == 1970) log.info('test mod')
""")
    # without the real eboot the simulated TDB is empty: the core must run Lua, report it and stop by itself
    for m,rc,txt in (("ok",6 if real else 5,"ran without errors" if real else "Lua is running inside the game"),("nomem",3,"has no free memory"),("lowmem",6 if real else 5,"16 MB: yes"),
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
raise SystemExit(not ok)
