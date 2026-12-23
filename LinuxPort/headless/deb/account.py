import os,base64,subprocess as sp,fcntl,re,json,threading,queue
from pathlib import Path
import tkinter as tk
from tkinter import simpledialog,messagebox
home=Path.home()/'.config/telegram-loom'
api=home/'telegram.env'
session=home/'native.session'
binary='/opt/telegram-loom/mtproto'
def configure():
    root=tk.Tk()
    root.withdraw()
    try:
        ident=simpledialog.askinteger('Telegram Loom','API ID (my.telegram.org)',minvalue=1,maxvalue=2147483647,parent=root)
        if not ident:raise SystemExit
        key=simpledialog.askstring('Telegram Loom','API hash',show='*',parent=root)
        if not key:raise SystemExit
        if not re.fullmatch('[a-fA-F0-9]{32}',key):
            messagebox.showerror('Telegram Loom','Invalid API hash')
            raise SystemExit(1)
        with api.open('x') as out:out.write(f'TELEGRAM_API_ID={ident}\nTELEGRAM_API_HASH={key}\n')
    finally:root.destroy()

def login():
    root=tk.Tk()
    root.title('Telegram Loom — Вход')
    root.configure(background='white')
    tk.Label(root,text='Вход в Telegram',bg='white',font=('Sans',18,'bold')).pack(padx=36,pady=(28,6))
    label=tk.Label(root,text='Подключение…',bg='white')
    label.pack(padx=12,pady=8)
    tk.Label(root,bg='white',text='На телефоне откройте Telegram\nНастройки → Устройства → Подключить устройство',font=('Sans',11)).pack(padx=24,pady=(4,24))
    q=queue.Queue()
    with api.open('rb') as f:
        p=sp.Popen([binary,'--root'],cwd=home,stdin=f,stdout=sp.PIPE,stderr=sp.STDOUT)
    def read():
        for line in p.stdout:
            if line.startswith(b'QR '):
                token=base64.urlsafe_b64encode(bytes.fromhex(line[3:].decode().strip())).rstrip(b'=')
                q.put(sp.check_output(['qrencode','-o','-','-s','6'],input=b'tg://login?token='+token))
            elif b'SESSION_PASSWORD_NEEDED' in line:q.put('2fa')
        p.wait()
        q.put(None)
    def poll():
        while not q.empty():
            image=q.get()
            if image is None:
                if not session.exists():messagebox.showerror('Telegram Loom','Вход не выполнен. Проверьте подключение и API ID/hash.')
                root.destroy()
                return
            if image=='2fa':
                messagebox.showerror('Telegram Loom','Ввод облачного пароля пока не поддерживается.')
                root.destroy()
                return
            label.photo=tk.PhotoImage(data=base64.b64encode(image))
            label.configure(image=label.photo,text='')
        root.after(100,poll)
    threading.Thread(target=read,daemon=True).start()
    try:
        poll()
        root.mainloop()
    finally:
        if p.poll() is None:p.terminate()
        p.wait()
    if not session.exists():raise SystemExit(1)

def initialize():
    global lock
    os.umask(0o077)
    home.mkdir(mode=0o700,parents=True,exist_ok=True)
    home.chmod(0o700)
    lock=(home/'app.lock').open('a')
    try:fcntl.flock(lock,fcntl.LOCK_EX|fcntl.LOCK_NB)
    except BlockingIOError:raise SystemExit
    if not api.exists():configure()
    if not session.exists():login()

def request(mode,peer):
    if mode not in ('--root','--loom','--history','--folders','--suggestions'):raise ValueError('unsupported request')
    payload=(json.dumps(peer).encode()+b'\n' if peer else b'')+api.read_bytes()
    return json.loads(sp.check_output([binary,mode],input=payload,cwd=home,timeout=60,stderr=sp.DEVNULL))
