#!/bin/bash
set -eu
cd "$(dirname "$0")"
c=loom-linux-check
f="$HOME/.config/loom-linux/telegram.env"
export PATH=/usr/local/bin:/opt/homebrew/bin:$PATH
docker start "$c" >/dev/null
docker cp dialogs.py "$c:/work/qr-env/dialogs.py"
tmp=$(docker exec "$c" mktemp /dev/shm/loom.XXXXXXXX)
trap 'docker exec "$c" rm -f "$tmp"' EXIT
if [[ -n ${TELEGRAM_API_ID:-} && -n ${TELEGRAM_API_HASH:-} ]]; then
    printf 'TELEGRAM_API_ID=%s\nTELEGRAM_API_HASH=%s\n' "$TELEGRAM_API_ID" "$TELEGRAM_API_HASH"
else
    chmod 600 "$f"
    cat "$f"
fi | docker exec -i "$c" sh -c 'cat > "$1"' sh "$tmp"
docker exec -it "$c" /work/qr-env/bin/python /work/qr-env/dialogs.py "$tmp"
