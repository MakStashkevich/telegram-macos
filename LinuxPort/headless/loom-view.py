from mac_panels import sidebar,body
from mac_panels import source as original,panels
import os,sys,subprocess as sp,json,tempfile,time,struct
from pathlib import Path
os.umask(0o077)
desktop='--ubuntu' in sys.argv
if desktop:import ubuntu_host
os.chdir('/work/Loom/Devkit/desktop/dist/LoomDesktop')
exe='/build/verified-desktop/debug/LoomSplit'
for path in ([exe,'libloom_gpui.so'] if desktop else [exe,'libloom_gpui.so','/build/loom-native']):
    flags=sp.check_output(['readelf','-Wl',path])
    if b'RWE' in flags or b'RW E' in flags: sys.exit('Unsafe ELF')
def cmd(*args):
    return sp.check_output(args)
def shot():
    return cmd('scrot','-z','-')
def send():
    data=shot()
    sys.stdout.buffer.write(struct.pack('>I',len(data))+data)
    sys.stdout.buffer.flush()
import select,datetime,contextlib

def rpc(mode, credentials, peer=None):
    if desktop:return ubuntu_host.request(mode,peer)
    if peer:
        credentials=json.dumps(peer).encode()+b'\n'+credentials
    return json.loads(sp.check_output(['/build/loom-native',mode],input=credentials,timeout=60,stderr=None if "--demo" in sys.argv else sp.DEVNULL))

@contextlib.contextmanager
def screen(source,model,folders,unread):
    with tempfile.TemporaryDirectory(dir='/dev/shm') as tmp:
        panels(Path(tmp),folders,unread)
        if model.pop('birthdaySetup',False): (Path(tmp)/'birthday-setup').touch()
        shared=Path('/build/loom-visual')
        media=json.loads((shared/'media.json').read_text())
        for file in set(media.values()):
            (Path(tmp)/file).symlink_to(shared/file)
        photos=model.pop('icons',{})
        for i,row in enumerate(model['state']['rows']['pinned']+model['state']['rows']['rest']):
            if photo:=photos.get(row['id']):
                name=f'portrait-{i}.jpg'
                (Path(tmp)/name).write_bytes(base64.b64decode(photo,validate=True))
                row['avatar']='photo:'+str(i)
                media[row['avatar']]=name
        (Path(tmp)/'media.json').write_text(json.dumps(media))
        f=Path(tmp)/'state.json'
        f.write_text(json.dumps(model,ensure_ascii=False))
        env=dict(os.environ,FONTCONFIG_FILE="/build/loom-visual/fonts.conf",LOOM_PANEL=tmp,LOOM_SIDEBAR_WIDTH=str(sidebar),XDG_RUNTIME_DIR=tmp,LD_LIBRARY_PATH=os.getcwd(),VK_ICD_FILENAMES='/usr/share/vulkan/icd.d/lvp_icd.json',WGPU_BACKEND='vulkan')
        if desktop:env["LD_LIBRARY_PATH"]+=":/opt/loom-test/usr/lib/swift/linux"
        if "--test" in sys.argv or "--demo" in sys.argv:env["LOOM_GEOMETRY_TEST"]="1"
        p=sp.Popen([exe,source,'--mock',str(f),'--prelude','/src/packages/LoomTelegram/Sources/LoomTelegram/Resources/prelude.loom','--icons',tmp+'/icons','--theme','assets/theme/themes.json','--strings','assets/Localizable.strings','--media',tmp+'/media.json'],env=env,bufsize=0,stdin=sp.DEVNULL,stdout=sp.PIPE,stderr=None if "--demo" in sys.argv else sp.DEVNULL)
        try:
            if desktop:
                global win
                win=ubuntu_host.window(p)
                yield p,Path(tmp)
                return
            for i in range(100):
                if p.poll()!=None: sys.exit('Loom exited '+str(p.returncode))
                if b'1060x740+' in cmd('xwininfo','-root','-tree'): break
                time.sleep(.05)
            else: sys.exit('Window timeout')
            for _ in range(60):
                if len(shot())>3000: break
                time.sleep(.1)
            time.sleep(.35)
            cmd('xdotool','mousemove','200','350')
            f.unlink(missing_ok=True)
            yield p,Path(tmp)
        finally:
            p.terminate()
            p.wait(timeout=5)

import textwrap,base64

def history(items,body,viewport_height):
    rows,table=[],{}
    def add(data,h):
        key=len(rows)+1
        rows.append(dict(h=h,k=key,r=0))
        table[str(key)]=data
    day=None
    for msg in reversed(items):
        date=datetime.datetime.fromtimestamp(msg['stamp'])
        if date.date()!=day:
            day=date.date()
            label=date.strftime('%B %d').replace(' 0',' ')
            if day.year!=datetime.date.today().year: label+=date.strftime(', %Y')
            width=len(label)*6+24
            left=(body-width)//2
            layers=[dict(k='fill.0',t='fill',x=left,y=4,w=width,h=22,r=11,c='#00000033'),
                    dict(k='text.0',t='text',x=left+10,y=7,s=[dict(text=label,color='#ffffff',size=12,weight='medium')])]
            add(dict(svc=True,kind='date',label=label,layers=layers),30)
        out=msg['out']
        web=msg.get('web')
        lines=[]
        for paragraph in msg['body'].splitlines():
            lines.extend(textwrap.wrap(paragraph,43 if web else 56,replace_whitespace=False) or [''])
        lines=lines or ['']
        name=msg['sender'][:38] if not out else ''
        bodywidth=max(len(l) for l in lines)*7.5
        width=346 if web else min(512,max(100,round(bodywidth)+92,len(name)*9+32))
        x=body-10-width if out else 10
        tx=x+13
        ty=26 if name else 7
        h=ty+len(lines)*17+8
        parts=[]
        boxes=[]
        if web:
            top=h+2
            cursor=top+6
            for n,value in enumerate(web):
                if not value:continue
                runs=[]
                for paragraph in value.splitlines():
                    runs.extend(textwrap.wrap(paragraph,40) or [''])
                runs=runs[:(8 if n==2 else 2)]
                color='#ffffff' if out else ('#2487bf' if n==0 else '#101418')
                parts.append(dict(x=tx+10,y=cursor,f={},s=[dict(text='\n'.join(runs),color=color,size=13,weight='medium' if n<2 else 'regular')]))
                cursor+=17*len(runs)+2
            boxes=[dict(x=tx,y=top,w=width-26,h=cursor-top+4,c='#ffffff20' if out else '#218ce814',r=6),
                   dict(x=tx,y=top,w=3,h=cursor-top+4,c='#ffffff' if out else '#2387c9',r=1)]
            h=cursor+26
        t=date.strftime('%I:%M %p').lstrip('0')
        bubble=dict(assetScale=2,direct=True,x=x,y=2,w=width,h=h,mask='bubble.out' if out else 'bubble.in',
                    fm='#4d93c9' if out else '#ffffff',slice='slice 18 20 18 20',
                    tx=tx,ty=ty,tf={},text=[dict(text='\n'.join(lines),size=14,color='#ffffff' if out else '#17212b')],
                    dx=x+width-68,dy=h-15,time=[dict(text=t,size=11,color='#dbefff' if out else '#738493')])
        if parts:bubble.update(parts=parts,boxes=boxes)
        if name:
            bubble['chrome']=dict(parts=[dict(x=tx,y=7,s=[dict(text=name,size=13,color='#2285bf',weight='medium')])])
        add(bubble,h+4)
    return dict(width=body,height=viewport_height,state=dict(rows=rows),libraries={'app.rowData':dict(byArgument=table)})

def read_event(p):
    if select.select([p.stdout],[],[],3)[0]:
        return p.stdout.readline().decode().strip()
    return ''

def update(p,tmp,info,items):
    page=tmp/'page.json'
    size=json.loads((tmp/'history-size.json').read_text())
    data=history(items,*size)
    page.write_text(json.dumps(data,ensure_ascii=False))
    marker=tmp/'next'
    marker.write_text(json.dumps(info))
    marker.rename(tmp/'ready')
    if desktop:ubuntu_host.wake(win)
    else:cmd('xdotool','mousemove','400','24','mousemove','430','24')
    result=read_event(p)
    if result!='loaded': print('poll',p.poll(),'marker',(tmp/'ready').exists(),'failed',result=='failed',file=sys.stderr); raise RuntimeError('History screen failed')
    page.unlink()
    time.sleep(.45)

def test_scroll(tmp):
    def panes():
        time.sleep(.6)
        result=[]
        for box in ('5,65,288,610','370,65,670,610'):
            data=cmd('scrot','-z','-a',box,'-')
            result.append(data[data.index(b'IDAT'):])
        return result
    a=panes()
    before=(tmp/'visible').read_text()
    cmd('xdotool','mousemove','700','370','click','--repeat','4','4')
    b=panes()
    after=(tmp/'visible').read_text()
    print('Visible range before/after',before,after)
    assert before!=after
    cmd('xdotool','mousemove','175','360','click','--repeat','4','5')
    c=panes()
    print('Scroll checks',a[0]==b[0],a[1]!=b[1],b[0]!=c[0],b[1]==c[1])
    assert a[0]==b[0] and a[1]!=b[1] and b[0]!=c[0] and b[1]==c[1]

def presence(value):
    kind,sep,stamp=value.partition(':')
    if not sep:return value
    age=time.time()-int(stamp)
    if kind=='online' and age<0:return 'online'
    if age<60:return 'last seen just now'
    if age<3600:
        minutes=int(age//60)
        return f"last seen {minutes} minute{'s' if minutes!=1 else ''} ago"
    dt=datetime.datetime.fromtimestamp(int(stamp))
    day='today' if dt.date()==datetime.date.today() else dt.strftime('%b %d, %Y')
    return 'last seen '+day+' at '+dt.strftime('%I:%M %p').lstrip('0')

def run():
    demo='--demo' in sys.argv
    test='--test' in sys.argv or demo
    if demo:
        model=json.load(open('fixtures/chatlist.list.mock.json'))
        model={k:model[k] for k in ('width','height','state')}
        hashes={}
    else:
        if not desktop and not Path('/work/loom-private/native.session').exists(): sys.exit('Run Native.command first')
        creds=None if desktop else sys.stdin.buffer.read(int(sys.stdin.buffer.readline()))
        model=rpc('--root',creds)
        hashes=model.pop('peers')
    rows=model['state']['rows']
    if not demo:
        try: model['birthdaySetup']=rpc('--suggestions',creds) is True
        except (sp.SubprocessError,ValueError): print('Suggestions unavailable',file=sys.stderr)
        allrows=rpc('--loom',creds)['state']['rows']
        archived=[r for k in ('pinned','rest') for r in allrows[k] if r.get('folder')==1]
        if archived:
            rows['head']=[dict(kind='archive',id='archive',height=70,title='Archived Chats',date='',text=[dict(text=', '.join(r['title'] for r in archived[:8]))],badge='',stories=[],collapsed=False)]
    model.update(width=sidebar,height=620)
    rows['width']=sidebar
    for row in rows['pinned']+rows['rest']:
        row['avatar']='avatar:'+row['title']
        if row.get('stamp'):
            dt=datetime.datetime.fromtimestamp(row['stamp'])
            row['date']=dt.strftime('%I:%M %p' if dt.date()==datetime.date.today() else '%d.%m').lstrip('0')
    titles={r['id']:r['title'] for r in rows['pinned']+rows['rest']}
    peer=None
    items=[]
    offsets=[0]
    folders=[dict(id=str(i),title=v) for i,v in enumerate(['All Chats','Work','Projects','News'])] if demo else rpc('--folders',creds)
    unread=sum(bool(r.get('badge')) for r in rows['pinned']+rows['rest'])
    if '--bench' in sys.argv:
        from bench import compare
        return compare(screen,original('chatlist.list'),model,folders,unread,creds,hashes,rpc,update,cmd,presence)
    with screen(original('chatlist.list'),model,folders,unread) as (p,tmp):
        if test:
            top=int((tmp/'first-chat').read_text())
            firstTap=f'tap 164 {top+30}'
            actions=iter([firstTap,'older','newer','nextChat','previousChat','2','1',f'tap 155 {top+100}','listTop'])
        elif desktop:events=ubuntu_host.events(p,win)
        else: send()
        while True:
            if test:
                line=next(actions,None)
                if line is None: return
            elif desktop:
                line=next(events,None)
                if line is None:return
            else:
                raw=sys.stdin.buffer.readline()
                if not raw: return
                line=raw.decode().strip()
            load=False
            if desktop and line.startswith('open:') and line[5:] in titles:
                peer=line[5:]
                offsets=[0]
                load=True
            elif line.startswith('scroll '):
                _,side,direction=line.split()
                if direction in ('4','5'):
                    cmd('xdotool','mousemove','180' if side=='0' else '710','360','click',direction)
                    time.sleep(.18)
            elif line in ('nextChat','previousChat','listTop') or line in tuple('123456789'):
                (tmp/'selection.next').write_text(line)
                (tmp/'selection.next').rename(tmp/'selection')
                if desktop:ubuntu_host.wake(win)
                else:cmd('xdotool','mousemove','410','24','mousemove','440','24')
                event=read_event(p)
                if event.startswith('open:') and event[5:] in titles:
                    peer=event[5:]
                    offsets=[0]
                    load=True
                    event=read_event(p)
                if event!='selectionEnd':raise RuntimeError('Keyboard selection timeout')
                if test and line=='listTop':
                    assert not load and (tmp/'top').read_text()=='ok'
                    print('Home returned list to top')
                    continue
            elif line.startswith('tap '):
                x,y=map(int,line.split()[1:])
                if 0<=x<sidebar and 0<=y<675:
                    cmd('xdotool','mousemove',str(x),str(y),'click','1')
                    event=read_event(p)
                    if event.startswith('open:') and event[5:] in titles:
                        peer=event[5:]
                        offsets=[0]
                        load=True
            elif peer and line in ('older','newer'):
                    if len(offsets)>1 and line=='newer':
                        offsets.pop()
                        load=True
                    elif line=='older' and len(items)==40:
                        offsets.append(items[-1]['id'])
                        load=True
            if test: assert load
            if load:
                notice=''
                if demo:
                    items=[dict(id=i,stamp=1700000000,out=i%2==0,sender='Анна',body='Привет! Проверяем перенос длинной строки в этом сообщении и как всё выглядит на экране.' if i%2 else 'Добрый день!') for i in range(10)]
                else:
                    try:
                        items=rpc('--history',creds,[peer,hashes[peer],str(offsets[-1])])
                        if not items: notice='Нет сообщений'
                    except (KeyError,ValueError,sp.SubprocessError) as error:
                        if test: raise RuntimeError('History request failed: '+type(error).__name__+' '+str(getattr(error,'returncode',''))) from None
                        notice='История недоступна'
                        items=[]
                selected=next(row for row in rows['pinned']+rows['rest'] if row['id']==peer)
                info=dict(key=peer,title=titles[peer],avatar=selected['avatar'],status=presence(selected.get('presence','')),older=str(int(len(items)==40)),newer=str(int(len(offsets)>1)),notice=notice)
                if test and not demo:(tmp/'visible').unlink(missing_ok=True)
                update(p,tmp,info,items)
                if test and not demo:
                    start,visible,active,total,released=map(int,(tmp/'visible').read_text().split())
                    assert 0<visible and start+visible<=len(history(items,*json.loads((tmp/"history-size.json").read_text()))["state"]["rows"])
                    print("Visible, active, total, released",visible,active,total,released,flush=True)
                if demo:
                    Path('/tmp/test-head.png').write_bytes(cmd('scrot','-z','-a',f'0,0,{sidebar},86','-'))
                    Path('/tmp/loom-synthetic.png').write_bytes(shot())
                    return
                if test:
                    print('Rows',len(items),'page',len(offsets),'frame bytes',len(shot()),flush=True)
                    ids={m['id'] for m in items}
                    if line==firstTap:
                        first=ids; initial=peer; assert len(ids)==40
                        assert visible<=active<total
                        for direction in ('4','5'):
                            cmd('xdotool','mousemove','700','370','click','--repeat','30','--delay','40',direction)
                            time.sleep(.6)
                            pos,n,live,count,removed=map(int,(tmp/'visible').read_text().split())
                            print('Scroll',direction,pos,n,live,count,removed,flush=True)
                            assert n<=live<count and removed>0
                            assert pos>start if direction=='4' else pos==start
                    elif line=='nextChat':
                        assert peer!=initial and ids
                        second=peer
                    elif line=='2':assert peer==second and ids
                    elif line in ('previousChat','1'):assert peer==initial and ids==first
                    elif line=='older': assert ids and ids.isdisjoint(first)
                    elif line=='newer': assert ids==first
                    else:
                        assert peer==second and ids
                        test_scroll(tmp)
            if not test and not desktop: send()
run()
