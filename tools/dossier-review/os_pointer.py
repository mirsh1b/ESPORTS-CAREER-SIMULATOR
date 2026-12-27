"""X11 driver for one isolated profile test; refuses non-local displays."""
import ctypes as C, ctypes.util as U, json, os, re, subprocess, sys, time
from pathlib import Path
assert re.fullmatch(r":\d+(?:\.\d+)?",os.environ.get("DISPLAY",""))
w=int(sys.argv[1]);h=1080 if w>=1800 else 720 if w>=1000 else 900
out=Path(sys.argv[2]).resolve();out.mkdir(parents=True,exist_ok=True)
X=C.CDLL(U.find_library("X11"));T=C.CDLL(U.find_library("Xtst"))
dty=C.c_void_p
X.XOpenDisplay.argtypes=[C.c_char_p];X.XOpenDisplay.restype=dty
X.XSync.argtypes=[dty,C.c_int];X.XCloseDisplay.argtypes=[dty]
X.XSetInputFocus.argtypes=[dty,C.c_ulong,C.c_int,C.c_ulong]
X.XStringToKeysym.argtypes=[C.c_char_p];X.XStringToKeysym.restype=C.c_ulong
X.XKeysymToKeycode.argtypes=[dty,C.c_ulong];X.XKeysymToKeycode.restype=C.c_uint
T.XTestFakeMotionEvent.argtypes=[dty,C.c_int,C.c_int,C.c_int,C.c_ulong]
T.XTestFakeButtonEvent.argtypes=[dty,C.c_uint,C.c_int,C.c_ulong]
T.XTestFakeKeyEvent.argtypes=[dty,C.c_uint,C.c_int,C.c_ulong]
d=X.XOpenDisplay(None);assert d
log=out/"route.log";req=out/"pointer.json"
env=dict(os.environ,DOSSIER_WIDTH=str(w),DOSSIER_SHOTS=str(out),DOSSIER_POINTER="1")
p=subprocess.Popen(["godot","--rendering-method","gl_compatibility","--display-driver","x11","--audio-driver","Dummy","--max-fps","60","--resolution",f"{w}x{h}","--position","0,0","--path",os.environ["QA_GAME"],"--script","res://tests/faceit_profile_dossier_test.gd"],env=env,stdout=log.open("w"),stderr=subprocess.STDOUT)
try:
 end=time.monotonic()+145
 while p.poll() is None and time.monotonic()<end:
  if req.is_file():
   try: msg=json.loads(req.read_text())
   except ValueError:time.sleep(.02);continue
   op=msg["op"]
   if op=="focus":X.XSetInputFocus(d,int(msg["window"]),2,0)
   elif op=="hover":
    x,y=msg["where"];assert 0<=x<3200 and 0<=y<2048
    T.XTestFakeMotionEvent(d,-1,int(x),int(y),0)
   elif op=="click":
    T.XTestFakeButtonEvent(d,1,1,0);X.XSync(d,0);time.sleep(.08);T.XTestFakeButtonEvent(d,1,0,0)
   elif op=="key":
    key=msg["key"];assert key in ["Right","Return","Escape"]
    code=X.XKeysymToKeycode(d,X.XStringToKeysym(key.encode()));assert code
    T.XTestFakeKeyEvent(d,code,1,0);X.XSync(d,0);time.sleep(.05);T.XTestFakeKeyEvent(d,code,0,0)
   else:raise ValueError(op)
   X.XSync(d,0);req.unlink()
  time.sleep(.015)
 if p.poll() is None:raise RuntimeError("bounded window timed out")
finally:
 if p.poll() is None:p.terminate()
 try:p.wait(2)
 except subprocess.TimeoutExpired:p.kill();p.wait()
 X.XCloseDisplay(d)
s=log.read_text();print("\n".join(l for l in s.splitlines() if any(k in l for k in ["DOSSIER_","PASS:","ERROR:","SCRIPT ERROR:"])))
sys.exit(0 if p.returncode==0 and "PASS: native FACEIT A dossier" in s and "SCRIPT ERROR:" not in s and "DOSSIER_POINTER_OK graph-keyboard" in s else 1)
