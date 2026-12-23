#!/bin/bash
set -eo pipefail
cd "$(dirname "$0")"
docker cp bench.py loom-linux-check:/build/bench.py
docker cp loom_catalog.py loom-linux-check:/build/loom_catalog.py
docker cp mac_panels.py loom-linux-check:/build/mac_panels.py
docker cp loom-view.py loom-linux-check:/build/loom-view.py
f="$HOME/.config/loom-linux/telegram.env"
{ echo "$(wc -c < "$f")"; cat "$f"; } | docker exec -i loom-linux-check xvfb-run -a -s "-screen 0 1060x740x24 -nolisten tcp" python3 /build/loom-view.py --bench
