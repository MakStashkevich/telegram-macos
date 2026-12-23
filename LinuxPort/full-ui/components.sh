#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
c=loom-linux-check
docker cp components.swift "$c:/work/full-ui/components.swift"
docker exec -i "$c" bash -es <<'BUILD'
cd /work/full-ui
source env.sh
d=aarch64-unknown-linux-gnu/debug
args=()
for pkg in TelegramIconsTheme UniqueGiftRenderer editor Svg NumberPluralization jpeg opus; do
    dir=/build/ui-$pkg/$d
    args+=(-I "$dir/Modules")
done
for pair in TelegramIconsTheme/{TelegramIconsTheme,PlatformServices,SwiftSignalKit} jpeg/Mozjpeg opus/OpusBinding editor/RichTextEditorCore UniqueGiftRenderer/UniqueGiftRenderer Svg/Svg NumberPluralization/NumberPluralization; do
    args+=(/build/ui-${pair%/*}/$d/${pair#*/}.build/*.swift.o)
done
for pair in Svg/SvgCore NumberPluralization/CPlural; do
    dir=/build/ui-${pair%/*}/$d/${pair#*/}.build
    args+=(-Xcc "-fmodule-map-file=$dir/module.modulemap" "$dir"/*.c.o)
done
for pair in jpeg/CJPEG opus/COggReader; do
    dir=/build/ui-${pair%/*}/$d/${pair#*/}.build
    args+=(-Xcc "-fmodule-map-file=$dir/module.modulemap")
done
for dir in /build/ui-{jpeg,opus,libopus}/$d; do
    while IFS= read -r f; do args+=("$f"); done < <(find "$dir" -name '*.c.o')
done
args+=(/build/ui-mozjpeg/libjpeg.a)
swiftc -typecheck -I /build/ui-Loom/$d/Modules navigation-core/*.swift
cp components.swift navigation-core/main.swift
trap 'rm -f navigation-core/main.swift' EXIT
swiftc -use-ld=lld navigation-core/{main,SectionStack,GlassLensFilterConfiguration,HorizontalScrollConsumer,SwipeTracker}.swift "${args[@]}" -o /build/ui-components
readelf -Wl /build/ui-components >/build/ui-components.elf
if grep -E 'RWE|RW E' /build/ui-components.elf;then exit 1;fi
BUILD
docker exec "$c" cat /build/ui-components | orb -m loom-desktop-test bash -ec '
umask 077
dir=$(mktemp -d)
trap "rm -rf -- \"$dir\"" EXIT
cd "$dir"
cat >probe
chmod 700 probe
LD_LIBRARY_PATH=/opt/telegram-loom/lib ./probe'
