from pathlib import Path
import json,os
sidebar=int(os.environ.get("LOOM_SIDEBAR_WIDTH","300"))
assert 240<=sidebar<=480
body=1060-sidebar-1
root=Path('/src/packages')
from loom_catalog import catalog
documents=catalog(root.parent)
def source(name):
    if name not in documents:raise LookupError(f'Missing Loom document: {name}')
    return Path(documents[name])

def panels(tmp,folders,unread):
    (tmp/"catalog.json").write_text(json.dumps(documents))
    (tmp/'bindings').mkdir(exist_ok=True)
    def save(name,w,h,**state):
        (tmp/'bindings'/(name+'.json')).write_text(json.dumps(dict(width=w,height=h,state=state)))
    icons=tmp/'icons'
    icons.mkdir()
    original=root/'TelegramTheme/Sources/TelegramTheme/Icons'
    for folder in (original,Path('assets/icons')):
        for file in folder.iterdir():
            link=icons/file.name
            if not link.is_symlink():link.symlink_to(file.absolute())
    tabs=[]
    for key in ('contacts','calls','chats','settings'):
        tabs.append(dict(key=key,title=key,icon='lottie',lottie='tab_'+key,badge=str(unread) if unread and key=='chats' else '',badgeFill='red',badgeInk='white'))
    for i,tab in enumerate(folders):
        title=tab['title']
        tab.update(badgeText='',badgeWidth=0,badgeHeight=0,unreadCount=0,matchesSelection=i==0,isAgents=False)
    save('chatlist.folders',sidebar,40,tabs=folders)
    save('main.tabbar',sidebar,84,viewport=dict(width=sidebar,height=84,hidden=False,empty=False),tabs=tabs,group=dict(selected=2,reorder=False,hidden=False))
    save('chatlist.header',sidebar,86,title=dict(text='Chats',status=False),metrics=dict(width=sidebar,height=86,buttons=0,sidebar=0,header=0,left=0,scale=2))
    save('chatlist.search-field',sidebar-20,30,width=sidebar-20,height=30,placement=3,facts=dict(focused=False,hasText=False,background='#ffffff',radius=15,inset=10,leftInset=10,icon='icon.searchField',iconW=13,iconH=13,placeholderW=80,placeholderH=16))
    save('chat.header.title',660,40,width=660)
    buttons=[dict(id=k,icon='theme:'+icon+':text',w=20,h=20,label=k) for k,icon in [('call','Icon_Peer_AudioCall'),('search','Icon_Profile_Search'),('menu','Icon_Menu_More')]]
    save('chat.header.cluster',120,40,width=120,panel=dict(buttons=buttons,done=False,duration=0))
    parts=[]
    for name,x,image in [('attach',10,'Icon_ChatAttach'),('emoji',body-103,'Icon_EmojiTabSmiles'),('voice',body-53,'Icon_RecordVoice')]:
        parts.append(dict(key=name,kind='iconbutton',x=x,y=10,w=40,h=40,o=1,d=0,od=0,st=dict(s=dict(role=name,icon='theme:'+image+':secondary',iw=23,ih=23))))
    save('chat.input',body,60,doc=dict(on=True,w=body,h=60),parts=parts,field=dict(on=True,x=61,y=19,w=body-183,h=26),fieldText='Message…')
    # The desktop SVG renderer ignores clipPath. Use the original silhouette
    # for single-color mask icons with a full-size solid backing plate.
    import re
    icon=icons/'Icon_NewMessage.svg'
    svg=icon.read_text()
    mask=re.search(r'<clipPath id="c1">(<path [^>]+/>)</clipPath>',svg)
    if mask and svg.count('<clipPath')==1:
        icon.unlink()
        icon.write_text(svg.split('<defs>')[0]+mask[1]+'</svg>')
