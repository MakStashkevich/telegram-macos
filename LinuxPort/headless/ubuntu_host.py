"""OrbStack desktop host. Keep account state in the existing Linux transport."""
import ctypes as C
import json,os,subprocess as sp,select,time
from pathlib import Path

def request(mode,peer):
    if mode not in ('--root','--loom','--history','--folders','--suggestions'):raise ValueError('unsupported request')
    args=json.dumps(peer).encode()+b'\n' if peer else b''
    script='(cat; cat "$HOME/.config/loom-linux/telegram.env") | docker exec -i loom-linux-check /build/loom-native "$1"'
    return json.loads(sp.check_output(['mac','sh','-c',script,'loom',mode],input=args,timeout=60))

def window(process):
    for _ in range(100):
        if process.poll()!=None:raise RuntimeError('Renderer exited')
        result=sp.run(['xdotool','search','--onlyvisible','--pid',str(process.pid)],stdout=sp.PIPE)
        if result.stdout.strip():return int(result.stdout.splitlines()[0])
        time.sleep(.1)
    raise RuntimeError('No renderer window')

def wake(win):
    position=dict(v.split('=',1) for v in sp.check_output(['xdotool','getmouselocation','--shell'],text=True).splitlines())
    sp.run(['xdotool','mousemove','--window',str(win),'400','24','mousemove','--window',str(win),'430','24','mousemove',position['X'],position['Y']],check=True)

def events(process,win):
    x=C.CDLL('libX11.so.6')
    x.XOpenDisplay.restype=C.c_void_p
    display=C.c_void_p(x.XOpenDisplay(None))
    if not display:raise RuntimeError('Display unavailable')
    x.XSelectInput(display,C.c_ulong(win),1)
    x.XFlush(display)
    fd=x.XConnectionNumber(display)
    event=(C.c_long*24)()
    keys={'Up':'previousChat','Down':'nextChat','Home':'listTop','Prior':'older','Next':'newer'}
    x.XKeysymToString.restype=C.c_char_p
    while process.poll() is None:
        ready=select.select([process.stdout,fd],[],[],.3)[0]
        if process.stdout in ready:
            data=process.stdout.readline()
            if not data:return
            if data.startswith(b'open:'):yield data.decode().strip()
        while x.XPending(display):
            x.XNextEvent(display,C.byref(event))
            if event[0]!=2:continue
            key=x.XKeysymToString(x.XLookupKeysym(C.byref(event),0))
            if key and key.decode() in keys:yield keys[key.decode()]
