"""Test installed UI on a separate X server with synthetic conversations."""
import sys,os,runpy,subprocess as sp,time
from pathlib import Path
os.chdir('/opt/telegram-loom')
sys.path.insert(0,os.getcwd())
sys.argv=['client.py','--ubuntu']
import account,ubuntu_host
account.initialize=lambda:None
def request(mode,peer):
    if mode=='--suggestions':return os.getenv('TEST_BIRTHDAY')=='1'
    if mode=='--folders':return [dict(id="0",title="All Chats")]
    if mode=='--history':
        return [dict(id=i,stamp=1700000000,out=bool(i%2),sender="Demo",body="Ubuntu ARM64 test") for i in range(40)]
    row=dict(id="u1",peerId="1",kind="chat",avatar="avatar:Demo",title="Demo",label="Demo",titleColor="text",date="",folder=0,stamp=1700000000,senderName="",text=[dict(text="Message")],typing="",badge="",tags=[],timer="",topic="",topicIcon="",inset=70,canMove=False,next="")
    return dict(icons={},peers={"u1":"0"},state=dict(rows=dict(head=[],pinned=[row],rest=[])))
account.request=ubuntu_host.request=request
def check(p,win):
    time.sleep(.8)
    assert os.readlink('/proc/'+str(p.pid)+'/exe')=='/opt/telegram-loom/LoomSplit'
    assert all(s not in Path('/proc/'+str(p.pid)+'/maps').read_text() for s in ['/work/','/build/','/opt/loom-test/'])
    y='222' if os.getenv('TEST_BIRTHDAY')=='1' else '152'
    sp.check_call(['xdotool','mousemove','--window',str(win),'140',y,'click','1'])
    assert p.stdout.readline().strip()==b'open:u1'
    yield 'open:u1'
    assert p.poll() is None
    print('Installed renderer and history OK')
ubuntu_host.events=check
runpy.run_path('client.py',run_name='__main__')
