#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
docker exec -i loom-linux-check bash -es <<'TEST'
cd /work/full-ui
source env.sh
for name in ring yuv;do
    /build/$name-test
    echo "$name OK"
done
swift test --package-path submodules/libwebp --scratch-path /build/ui-libwebp -j 4
swift test --package-path submodules/telegram-ios/submodules/libphonenumber --scratch-path /build/ui-phone -j 4
TEST
docker exec -i loom-linux-check python3 - <full-ui/check-plan.py
