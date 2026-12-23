#!/bin/bash
set -eu
cd "$(dirname "$0")"
docker cp loom_catalog.py loom-linux-check:/build/loom_catalog.py
docker exec -i loom-linux-check bash -es <<'TEST'
cd /work/Loom/Devkit/desktop/dist/LoomDesktop
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
dir="$root/packages/Future/Sources/Views/Loom"
mkdir -p "$dir"
printf 'import "./helper.loom"\nText(label())\n' >"$dir/new.loom"
check(){
 python3 /build/loom_catalog.py "$root" >"$root/catalog.json"
 /build/verified-desktop/debug/LoomSplit --check-loom "$root/catalog.json" /src/packages/LoomTelegram/Sources/LoomTelegram/Resources/prelude.loom
}
echo 'func label() = "First"' >"$dir/helper.loom"
check
echo 'func label() = ' >"$dir/helper.loom"
if check >"$root/log" 2>&1;then exit 1;fi
grep 'FAIL new ' "$root/log"
echo 'func label() = "Changed"' >"$dir/helper.loom"
check
TEST
