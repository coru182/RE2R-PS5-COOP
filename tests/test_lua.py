import subprocess, tempfile, os
H=os.path.dirname(os.path.abspath(__file__)); ok=True
real=bool(os.environ.get("EBOOT"))
with tempfile.TemporaryDirectory() as d:
    os.mkdir(d+'/mod')
    open(d+'/mod/a.lua','w').write("""assert(os.date('!%Y-%m-%d %H:%M:%S %a %b %j', 951827696) == '2000-02-29 12:34:56 Tue Feb 060')
assert(os.time({year=2026, month=12, day=27, hour=18}) == 1798394400)
assert(os.date('*t', 0).year == 1970) log.info('test mod')
""")
    # without the real eboot the simulated TDB is empty: the core must run Lua, report it and stop by itself
    for m,rc,txt in (("ok",6 if real else 5,"ran without errors" if real else "Lua is running inside the game"),("nomem",3,"has no free memory"),("lowmem",6 if real else 5,"16 MB: yes"),
                     ("other",1,"Nothing was modified"),("dirty",1,"already loaded"),("nofunc",1,"missing 'strtod'")):
        r=subprocess.run([H+"/../re2lua_pc"],env={**os.environ,"MODE":m,"OUT":d},capture_output=True,text=True)
        g=r.returncode==rc and txt in r.stdout; ok&=g; print("OK " if g else "FAIL","lua:",m)
        if not g or (real and m=="ok"): print(r.returncode,r.stdout,r.stderr)
raise SystemExit(not ok)
