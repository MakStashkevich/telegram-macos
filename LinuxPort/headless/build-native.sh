#!/bin/bash
set -eu
cd "$(dirname "$0")"
c=loom-linux-check
d=/work/ios/third-party/mtproto-engine
docker start "$c" >/dev/null
docker exec "$c" install -d -m 700 /work/loom-private
docker cp native.swift "$c:/work/ios/submodules/TelegramCore/CLI/main.swift"
docker exec "$c" bash -ec '
cd /work/ios/submodules/TelegramCore/CLI
src=/src/packages/TelegramUtils/Sources/TelegramUtils/ImageCompression.swift
sed -n "/^private let tinyThumbnailHeaderPattern/,/^}/p" "$src" > /tmp/thumbnail.swift
grep -q "func decodeTinyThumbnail" /tmp/thumbnail.swift
cat /tmp/thumbnail.swift main.swift >/tmp/dialog-main.swift
cp /tmp/dialog-main.swift main.swift
export CC=/usr/bin/clang-17
sed "s/swift build/swift build --disable-automatic-resolution --product LinuxDialogs/" /log/core-deps | bash -e'
docker cp native.rs "$c:$d/crates/mtproto-core/examples/loom_native.rs"
docker exec -w "$d" "$c" bash -ec '
~/.cargo/bin/cargo +stable build --locked --offline -p mtproto-core --example loom_native
for t in target/debug/examples/loom_native /build/core-linux-deps/*/debug/LinuxDialogs; do
readelf -Wl "$t" >/tmp/loom-native.elf
if grep -E "RWE|RW E" /tmp/loom-native.elf;then exit 1;fi
done
cp target/debug/examples/loom_native /build/loom-native'
