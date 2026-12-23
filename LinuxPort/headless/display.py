import subprocess as sp, base64, sys, os
from pathlib import Path
os.umask(0o077)
status=Path.home()/'.config/loom-linux/native-status'
status.write_text('starting\n')
def note(text):
    with status.open('a') as f:
        print(text,file=f)
with (status.parent/'telegram.env').open() as env:
    p=sp.Popen(['docker','exec','-i','loom-linux-check','/build/loom-native'],stdin=env,stdout=sp.PIPE,stderr=sp.STDOUT)
listing=False
qr=False
try:
    for raw in p.stdout:
        line=raw.decode().rstrip()
        if listing:
            print(''.join(c for c in line if c.isprintable()))
        elif line.startswith('QR '):
            if not sys.stdout.isatty(): sys.exit('Terminal required')
            if not qr: print('\033[?1049h',end='')
            qr=True
            print('\033[H\033[2JTelegram → Устройства → Подключить устройство',flush=True)
            data=base64.urlsafe_b64encode(bytes.fromhex(line[3:])).rstrip(b'=')
            sp.run(['qrencode','-t','ANSIUTF8','-m','3'],input=b'tg://login?token='+data,check=True)
            note('QR')
        else:
            if qr: print('\033[?1049l',end='');qr=False
            if line=='LIST': continue
            if line.startswith('Dialogs: ') and line[9:].isdigit(): listing=True
            if line.startswith(('Rust MTProto DC','RPC ','Native error at line ','Dialogs: ')) or line=='Authorized': note(line)
            print(line)
    rc=p.wait()
    note('exit '+str(rc))
    sys.exit(rc)
finally:
    if qr: print('\033[?1049l',end='')
    if p.poll() is None: p.terminate()
