#!/bin/bash
set -eu
cd "$(dirname "$0")"
docker cp loom_catalog.py loom-linux-check:/build/loom_catalog.py
docker exec loom-linux-check bash -ec '
cd /work/Loom/Devkit/desktop/dist/LoomDesktop
index=$(mktemp)
trap "rm -f $index" EXIT
python3 /build/loom_catalog.py /src >"$index"
/build/verified-desktop/debug/LoomSplit --check-loom "$index" /src/packages/LoomTelegram/Sources/LoomTelegram/Resources/prelude.loom'
