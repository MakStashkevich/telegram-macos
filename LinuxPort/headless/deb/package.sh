#!/bin/bash
set -euo pipefail
stage=$(cat ~/.loom-deb-stage)
app="$stage/opt/telegram-loom"
test -x "$app/LoomSplit"
mkdir -p "$stage"/{DEBIAN,usr/bin,usr/share/applications}
cat >"$stage/DEBIAN/control" <<'CONTROL'
Package: telegram-loom-local
Version: 0.1.0+git44da578e-1
Architecture: arm64
Maintainer: Local build <local@localhost>
Depends: python3, python3-tk, qrencode, xdotool, binutils, libicu74, libuv1t64, libcurl4t64, libssl3t64, libx11-6, libxcb1, libxcb-xkb1, libxkbcommon-x11-0, libfreetype6, libfontconfig1, libvulkan1, mesa-vulkan-drivers, libstdc++6, zlib1g, fonts-noto-color-emoji
Description: Experimental read-only Telegram Loom client for Ubuntu 24.04 X11
CONTROL
cat >"$stage/usr/bin/telegram-loom" <<'LAUNCH'
#!/bin/sh
set -eu
umask 077
cd /opt/telegram-loom
unset PYTHONPATH PYTHONHOME LD_PRELOAD
export LD_LIBRARY_PATH=/opt/telegram-loom/lib:/opt/telegram-loom
if [ "${1:-}" = --check-adapters ]; then
    work=$(mktemp -d)
    trap 'rm -rf -- "$work"' EXIT
    cd "$work"
    export LOOM_FFMPEG=/opt/telegram-loom/ffmpeg
    /opt/telegram-loom/ui-probe
    test -s test.mp4
    exit 0
fi
exec /usr/bin/python3 -sB client.py --ubuntu
LAUNCH
sed 's|/opt/loom-test/telegram-loom|/usr/bin/telegram-loom|;s/(Linux test)/(Ubuntu ARM64)/' telegram-loom.desktop >"$stage/usr/share/applications/telegram-loom-local.desktop"
cp loom_catalog.py deb/account.py "$app/"
sed 's|/src/packages|/opt/telegram-loom/packages|g' mac_panels.py >"$app/mac_panels.py"
{ echo 'from account import request'; sed -n '/^import ctypes/,/^def request/{ /^def request/!p; };/^def window/,$p' ubuntu_host.py; } >"$app/ubuntu_host.py"
sed -e 's|/work/Loom/Devkit/desktop/dist/LoomDesktop|/opt/telegram-loom|g;s|/src/packages|/opt/telegram-loom/packages|g;s|/build/verified-desktop/debug/|/opt/telegram-loom/|g;s|/build/loom-visual|/opt/telegram-loom/visual|g;s|/build/loom-native|/opt/telegram-loom/mtproto|g;s|/opt/loom-test/usr/lib/swift/linux|/opt/telegram-loom/lib|g;s|/work/loom-private/native.session|native.session|g' -e '/^run()$/i import account\naccount.initialize()' loom-view.py >"$app/client.py"
echo '<fontconfig><include>/etc/fonts/fonts.conf</include><dir>/opt/telegram-loom/visual/inter</dir><cachedir prefix="xdg">fontconfig</cachedir></fontconfig>' >"$app/visual/fonts.conf"
for f in LoomSplit LinuxDialogs; do patchelf --set-rpath '$ORIGIN/lib:$ORIGIN' "$app/$f"; done
for f in "$app"/{LinuxDialogs,LoomSplit,ui-probe,mtproto,libloom_gpui.so}; do
    if readelf -Wl "$f"|grep -E 'RWE|RW E';then exit 1;fi
    if LD_LIBRARY_PATH="$app/lib:$app" ldd "$f"|grep 'not found';then exit 1;fi
done
if find "$stage" \( -name '*.session' -o -name '*.env' -o -name '*.new' \) | grep .;then exit 1;fi
test -x "$app/ffmpeg"
chmod -R u+rwX,go+rX,go-w "$stage"
chmod 755 "$stage/usr/bin/telegram-loom"
dpkg-deb --root-owner-group -Zxz -z2 --threads-max=4 --build "$stage" "$HOME/telegram-loom-arm64.deb"
