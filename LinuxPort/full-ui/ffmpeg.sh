#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../log/ui-ffmpeg"
file=imageio_ffmpeg-0.6.0-py3-none-manylinux2014_aarch64.whl
echo "1d47bebd83d2c5fc770720d211855f208af8a596c82d17730aa51e815cdee6dc  $file" | shasum -a 256 -c -
unzip -p "$file" imageio_ffmpeg/binaries/ffmpeg-linux-aarch64-v7.0.2 | docker exec -i loom-linux-check bash -ec 'mkdir -p /build/ui-ffmpeg; cat >/build/ui-ffmpeg/ffmpeg;chmod 755 /build/ui-ffmpeg/ffmpeg; /build/ui-ffmpeg/ffmpeg -version|head -1'
