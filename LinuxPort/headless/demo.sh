#!/bin/bash
set -e
cd "$(dirname "$0")"
docker cp loom_catalog.py loom-linux-check:/build/loom_catalog.py
docker cp mac_panels.py loom-linux-check:/build/mac_panels.py
docker cp loom-view.py loom-linux-check:/build/loom-view.py
docker exec loom-linux-check xvfb-run -a -s "-screen 0 1060x740x24 -nolisten tcp" python3 /build/loom-view.py --demo
docker cp loom-linux-check:/tmp/loom-synthetic.png /tmp/loom-synthetic.png
