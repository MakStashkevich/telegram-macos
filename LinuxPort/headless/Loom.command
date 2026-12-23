#!/bin/bash
set -eu
cd "$(dirname "$0")"
export PATH=/opt/homebrew/bin:/usr/local/bin:$PATH
docker start loom-linux-check >/dev/null
docker cp loom_catalog.py loom-linux-check:/build/loom_catalog.py
docker cp mac_panels.py loom-linux-check:/build/mac_panels.py
docker cp loom-view.py loom-linux-check:/build/loom-view.py
dir="$HOME/Library/Caches/loom-linux-local"
mkdir -p "$dir"
if [[ ! -x "$dir/Viewer" || Viewer.swift -nt "$dir/Viewer" ]]; then
    swiftc -swift-version 5 Viewer.swift -o "$dir/Viewer"
fi
exec "$dir/Viewer"
