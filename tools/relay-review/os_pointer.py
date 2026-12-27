"""Feed only mouse coordinates supplied by our Godot QA scenario to its own disposable Xvfb."""
import ctypes as C, ctypes.util as U, json, os, re, subprocess, sys, time
from pathlib import Path
w,h=map(int,sys.argv[1].split('x')); out=Path(sys.argv[2]).resolve(); script=Path(sys.argv[3]).resolve()
out.mkdir(parents=True,exist_ok=True)
project=Path(os.environ['QA_GAME']).resolve()
X=C.CDLL(U.find_library('X11')); T=C.CDLL(U.find_library('Xtst'))
P=C.c_void_p
X.XOpenDisplay.argtypes=[C.c_char_p]; X.XOpenDisplay.restype=P
X.XSync.argtypes=[P,C.c_int]; X.XCloseDisplay.argtypes=[P]
X.XSetInputFocus.argtypes=[P,C.c_ulong,C.c_int,C.c_ulong]
T.XTestFakeMotionEvent.argtypes=[P,C.c_int,C.c_int,C.c_int,C.c_ulong]
T.XTestFakeButtonEvent.argtypes=[P,C.c_uint,C.c_int,C.c_ulong]
d=X.XOpenDisplay(None); assert d
pointer=out/'pointer_request.json'
def hover(x,y):
 assert 0<=x<3200 and 0<=y<2048,(x,y)
 T.XTestFakeMotionEvent(d,-1,int(x),int(y),0);X.XSync(d,0)
def click():
 T.XTestFakeButtonEvent(d,1,1,0);X.XSync(d,0);time.sleep(.07);T.XTestFakeButtonEvent(d,1,0,0);X.XSync(d,0)
def stop(p):
 if p.poll() is None: p.terminate()
 try:p.wait(2)
 except subprocess.TimeoutExpired:p.kill();p.wait()
p=subprocess.Popen(["godot","--rendering-method","gl_compatibility","--display-driver","x11","--audio-driver","Dummy","--max-fps","60","--resolution",f"{w}x{h}","--position","0,0","--path",str(project),"--script",str(script),"--",f"--size={w}x{h}",f"--shots={out}","--os-pointer","--require-relay"],stdout=(out/'route.log').open('w'),stderr=subprocess.STDOUT)
try:
 end=time.monotonic()+120
 while p.poll() is None and time.monotonic()<end:
  if pointer.is_file():
   try: msg=json.loads(pointer.read_text())
   except ValueError: time.sleep(.02);continue
   if msg["op"]=="focus":
    # Native handle belongs to this single test process in its own local Xvfb.
    X.XSetInputFocus(d,int(msg["window"]),2,0);X.XSync(d,0)
   elif msg["op"]=="hover":hover(*msg["where"])
   elif msg["op"]=="click":click()
   else:raise ValueError("unexpected QA pointer operation")
   pointer.unlink()
  time.sleep(.02)
 if p.poll() is None:raise RuntimeError('No more than 120s per viewport')
finally:stop(p);X.XCloseDisplay(d)
log=(out/'route.log').read_text()
print('\n'.join(l for l in log.splitlines() if re.search(r'ROUTES RESULT|QA_FAIL|SCRIPT ERROR|^ERROR:',l)))
sys.exit(0 if p.returncode==0 and re.search(r'ROUTES RESULT \d+ CHECKS, 0 FAILURES',log) and 'SCRIPT ERROR:' not in log and 'QA_FAIL' not in log else 1)
