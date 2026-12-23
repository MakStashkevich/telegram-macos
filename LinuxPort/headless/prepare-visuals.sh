#!/bin/bash
set -eu
cd "$(dirname "$0")"
docker exec loom-linux-check bash -ec '
mkdir -p /build/loom-visual; cd /build/loom-visual
if [ ! -e usr/lib/aarch64-linux-gnu/librlottie.so.0-1 ] || [ ! -d usr/share/fonts/opentype/inter ]; then
 apt-get download librlottie0-1=0.1+dfsg-4ubuntu1.1 fonts-inter=4.0+ds-1
 for pkg in *.deb; do dpkg-deb -x "$pkg" .; done
fi'
docker exec -i -w /build/loom-visual loom-linux-check python3 - <<'PY'
from ctypes import *
import gzip, json, os
from pathlib import Path
lib=CDLL('usr/lib/aarch64-linux-gnu/librlottie.so.0-1')
cairo=CDLL('libcairo.so.2')
def api(lib,name,result,*args):
    f=getattr(lib,name)
    f.restype=result
    f.argtypes=args
    return f
ptr=c_void_p
load=api(lib,'lottie_animation_from_data',ptr,c_char_p,c_char_p,c_char_p)
frames=api(lib,'lottie_animation_get_totalframe',c_size_t,ptr)
draw=api(lib,'lottie_animation_render',None,ptr,c_size_t,ptr,c_size_t,c_size_t,c_size_t)
surface=api(cairo,'cairo_image_surface_create_for_data',ptr,ptr,c_int,c_int,c_int,c_int)
png=api(cairo,'cairo_surface_write_to_png',c_int,ptr,c_char_p)
media=Path('/work/Loom/Devkit/desktop/dist/LoomDesktop/assets/media')
index=json.loads((media/'media.json').read_text())
for name in set(index.values()):
    link=Path(name)
    if not link.exists():link.symlink_to(media/name)
for path in Path('/src/Resources/tgs').glob('tab_*.tgs'):
    name=path.stem
    data=path.read_bytes()
    anim=load(gzip.decompress(data) if data.startswith(b'\x1f\x8b') else data,name.encode(),b'')
    assert anim and frames(anim)>0
    size=144
    pixels=(c_uint32*(size*size))()
    draw(anim,frames(anim)-1,pixels,size,size,4*size)
    assert any(pixels),name
    for i,p in enumerate(pixels):
        a=p>>24
        rgb=(32,133,214) if name=='tab_chats' else (0,0,0)
        pixels[i]=(a<<24)|sum((v*a//255)<<shift for v,shift in zip(rgb,[16,8,0]))
    img=surface(pixels,0,size,size,4*size)
    assert png(img,(name+'.png').encode())==0
    index[name]=name+'.png'
    print(name,frames(anim))
Path('media.json').write_text(json.dumps(index))
Path('fonts.conf').write_text('<fontconfig><include>/etc/fonts/fonts.conf</include><dir>/build/loom-visual/usr/share/fonts/opentype/inter</dir><cachedir>/build/loom-visual/cache</cachedir></fontconfig>')
PY
