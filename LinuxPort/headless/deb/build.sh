#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
c=loom-linux-check
vm=loom-desktop-test
test "$(git -C ../app rev-parse --short=8 HEAD)" = 44da578e
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
sed 's|/src/packages/|/opt/telegram-loom/packages/|g' panels.swift >"$tmp/panels.swift"
sed -e 's|cd "$(dirname "$0")"|:|' -e 's|docker cp panels.swift|docker cp "$1/panels.swift"|' -e 's|/debug/LoomSplit|/debug/LoomDeb|g' build-events.sh >"$tmp/events"
bash "$tmp/events" "$tmp"
bash ../full-ui/ubuntu-smoke.sh
sed -e 's|/work/loom-private/native.session|native.session|' -e 's|/build/core-linux-deps/aarch64-unknown-linux-gnu/debug/LinuxDialogs|/opt/telegram-loom/LinuxDialogs|' native.rs >"$tmp/native.rs"
d=/work/ios/third-party/mtproto-engine
docker cp "$tmp/native.rs" "$c:$d/crates/mtproto-core/examples/loom_deb.rs"
docker exec -w "$d" "$c" bash -ec '~/.cargo/bin/cargo +stable build --locked --offline -p mtproto-core --example loom_deb; install -m755 target/debug/examples/loom_deb /build/loom-deb-native'
docker exec -i "$c" bash -es <<'BUILD'
stage=$(mktemp -d)
echo "$stage" >/tmp/loom-deb-stage
cd "$stage"
cp /build/verified-desktop/debug/LoomDeb LoomSplit
cp /build/loom-deb-native mtproto
cp /build/ui-ffmpeg/{ui-probe,ffmpeg} .
cp /build/core-linux-deps/aarch64-unknown-linux-gnu/debug/LinuxDialogs .
dist=/work/Loom/Devkit/desktop/dist/LoomDesktop
cp -rL "$dist"/{assets,libloom_gpui.so} .
mkdir lib visual
ldd ./LinuxDialogs ./LoomSplit |awk '$3 ~ /^\/usr\/lib\/swift\// {print $3}' |sort -u | xargs -I{} cp -L '{}' lib/
cp -L /build/loom-visual/{*.png,media.json,plane.tgs,sample.gif,sample.webm} visual/
cp -rL /build/loom-visual/usr/share/fonts/opentype/inter visual/
for f in LoomSplit mtproto LinuxDialogs; do
  strip --strip-debug "$f"
  readelf -Wl "$f" > /tmp/loom-deb-elf
  if grep -Eq 'RWE|RW E' /tmp/loom-deb-elf;then exit 1;fi
done
cd /src
cp -rL --parents packages/{LoomTelegram/Sources/LoomTelegram/Resources,TelegramTheme/Sources/TelegramTheme/Icons} "$stage/"
python3 /build/loom_catalog.py /src "$stage"
BUILD
docker exec "$c" bash -ec 'cd "$(cat /tmp/loom-deb-stage)"; tar cf - .' | orb -m "$vm" bash -ec 'cd ~; stage=$(mktemp -d); echo "$stage" > .loom-deb-stage; mkdir -p "$stage/opt/telegram-loom"; tar xf - -C "$stage/opt/telegram-loom"'
orb -m "$vm" bash deb/package.sh
