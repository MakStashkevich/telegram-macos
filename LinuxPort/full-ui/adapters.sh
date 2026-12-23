#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
c=loom-linux-check
docker exec "$c" mkdir -p /work/full-ui/adapters
docker cp Layer.swift "$c:/work/full-ui/adapters/"
docker cp layer-test.swift "$c:/work/full-ui/adapters/"
docker cp gif "$c:/work/full-ui/adapters/"
docker cp shelf "$c:/work/full-ui/adapters/"
docker exec -i "$c" python3 - <adapters.py
docker exec -i "$c" python3 - <platform-ui.py
docker exec -i "$c" bash <jpeg-deps.sh
docker exec -i "$c" python3 - <media.py
