#!/bin/bash
set -eo pipefail
cd "$(dirname "$0")"
c=loom-linux-check
docker cp dialogs.py "$c:/work/qr-env/dialogs.py"
docker exec -w /work/qr-env "$c" bin/python check.py
docker exec -i "$c" sh -c 'f=$(mktemp /dev/shm/loom.XXXXXXXX); cat > "$f"; /work/qr-env/bin/python /work/qr-env/dialogs.py "$f" >/dev/null' < ~/.config/loom-linux/telegram.env
docker exec "$c" tail /work/loom-private/progress
