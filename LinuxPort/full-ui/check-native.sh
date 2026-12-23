#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
docker exec -i loom-linux-check bash -ec 'cd /work/full-ui
mkdir -p /build/ui-ring-test/include/RingBuffer
python3 - >/build/ui-ring-test/include/RingBuffer/RingBuffer.h
clang-17 -fuse-ld=lld -fsanitize=address,undefined -g -O1 -Wall -Werror -I/build/ui-ring-test/include RingBuffer.c ring-test.c -o /build/ui-ring-test/san
/build/ui-ring-test/san
clang-17 -fuse-ld=lld -fsanitize=address,undefined -g -O1 -Wall -Werror -Isubmodules/telegram-ios/submodules/YuvConversion/PublicHeaders submodules/telegram-ios/submodules/YuvConversion/YUV.c yuv-test.c -o /build/ui-ring-test/san-yuv
/build/ui-ring-test/san-yuv
echo "RingBuffer and YUV tests passed with ASan and UBSan"' <full-ui/ring-header.py
