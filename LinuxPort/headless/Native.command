#!/bin/bash
set -eu
cd "$(dirname "$0")"
export PATH=/opt/homebrew/bin:/usr/local/bin:$PATH
docker start loom-linux-check >/dev/null
exec python3 display.py
