import subprocess, tempfile, os
exe=os.path.join(os.path.dirname(os.path.abspath(__file__)),"..","re2hook_pc")
ok=True
with tempfile.TemporaryDirectory() as d:
    for b in "01":
     for m,rc,txt in (("ok",0,"WORKS (method 1). InputSystem"),("second",0,"WORKS (method 1). GUIMaster"),("none",6,"no function"),("dataonly",3,"but code is not"),("perm",0,"method 2). Input"),("kernel",0,"method 3). Input"),("codekernel",0,"method 3). Input"),("silent",2,"no method"),("other",1,"Nothing was modified"),("busy",2,"is not free")):
        r=subprocess.run([exe],env={"MODE":m,"OUT":d,"BUILD":b},capture_output=True,text=True)
        g=r.returncode==rc and txt in r.stdout; ok&=g; print("OK " if g else "FAIL","hook: build",b,m)
        if not g: print(r.returncode,r.stdout,r.stderr)
raise SystemExit(not ok)
