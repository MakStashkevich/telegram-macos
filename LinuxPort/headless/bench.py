"""Replay two in-memory history snapshots against the same Linux binary."""
import copy,os,time
from pathlib import Path

def stats(p):
    proc=Path('/proc')/str(p.pid)
    fields=(proc/'stat').read_text().split(') ')[1].split()
    mem={k:int(v.split()[0])/1024 for line in (proc/'smaps_rollup').read_text().splitlines()[1:] if ':' in line for k,v in [line.split(':',1)]}
    return (int(fields[11])+int(fields[12]))/os.sysconf('SC_CLK_TCK'),mem['Rss'],mem['Pss']

def compare(screen,src,model,folders,unread,creds,hashes,rpc,update,cmd,presence):
    rows=model['state']['rows']
    pages=[]
    for row in (rows['pinned']+rows['rest'])[:2]:
        key=row['id']
        items=rpc('--history',creds,[key,hashes[key],'0'])
        assert items
        pages.append((dict(key=key,title=row['title'],status=presence(row.get('presence','')),notice='',older='1',newer='0'),items))
    for mode in ('eager','lazy','lazy','eager','trace'):
        os.environ['LOOM_EAGER_TEST']=str(int(mode=='eager'))
        os.environ['LOOM_LIFETIME']=str(int(mode=='trace'))
        data=copy.deepcopy(model)
        with screen(src,data,copy.deepcopy(folders),unread) as (p,tmp):
            def load(i):
                section=data['state']['rows']
                info,items=pages[i]
                update(p,tmp,dict(info,avatar=(section['pinned']+section['rest'])[i]['avatar']),items)
            def scroll():
                for direction in ('4','5'):
                    cmd('xdotool','mousemove','700','370','click','--repeat','30','--delay','40',direction)
                    time.sleep(.45)
            load(0)
            scroll()
            print(mode,'warm',stats(p),flush=True)
            for i in range(1,21 if mode=='trace' else 5):
                t=time.monotonic()
                cpu=stats(p)[0]
                load(1)
                load(0)
                c,r,m=stats(p)
                print(mode,i,'switch',round(c-cpu,3),round(time.monotonic()-t,3),round(r,2),round(m,2),flush=True)
                if mode!='trace' or i%5==0:
                    t=time.monotonic()
                    scroll()
                    d,r,m=stats(p)
                    print(mode,i,'scroll',round(d-c,3),round(time.monotonic()-t,3),round(r,2),round(m,2),flush=True)
                if mode=='trace':
                    print('weak',i,(tmp/'lifetime').read_text(),flush=True)
