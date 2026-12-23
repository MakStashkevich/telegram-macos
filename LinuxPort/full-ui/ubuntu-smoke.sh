#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
c=loom-linux-check
docker cp ubuntu-smoke.swift "$c:/work/full-ui/adapters/"
docker exec -i "$c" bash -es <<'BUILD'
cd /work/full-ui
source env.sh
d=aarch64-unknown-linux-gnu/debug
s=/build/ui-shelf/$d
g=/build/ui-gif/$d
l=/build/ui-Loom/$d
w=/build/ui-widget/$d
swiftc -use-ld=lld -I "$s/Modules" -I "$g/Modules" -I "$l/Modules" -I "$w/Modules" \
    -Xcc -fmodule-map-file="$s/CShelf.build/module.modulemap" adapters/ubuntu-smoke.swift \
    "$s"/ShelfPack.build/*.swift.o "$s"/CShelf.build/Bridge.cpp.o -lstdc++ \
    "$g"/{PlatformServices,TGGifConverter}.build/*.swift.o "$w"/WidgetSandboxProtocol.build/*.swift.o \
    "$l"/{LoomCoreAnimation,LoomCoreAnimationCA,LoomGeometry}.build/*.swift.o -o /build/ui-ffmpeg/ui-probe
for exe in /build/ui-ffmpeg/{ui-probe,ffmpeg};do
    readelf -Wl "$exe" >/build/ui-ffmpeg/permissions
    if grep -E 'RWE|RW E' /build/ui-ffmpeg/permissions; then exit 1;fi
done
BUILD
docker exec "$c" tar cf - -C /build/ui-ffmpeg ui-probe ffmpeg | orb -m loom-desktop-test bash -ec '
umask 077
dir=$(mktemp -d)
trap "rm -rf -- \"$dir\"" EXIT
cd "$dir"
tar xf -
LD_LIBRARY_PATH=/opt/telegram-loom/lib LOOM_FFMPEG="$dir/ffmpeg" ./ui-probe
test -s test.mp4'
