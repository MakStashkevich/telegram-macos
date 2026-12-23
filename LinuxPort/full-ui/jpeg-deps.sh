#!/bin/bash
set -euo pipefail
mkdir -p /build/ui-make
cd /build/ui-make
file=make_4.3-4.1build2_arm64.deb
test -f "$file" || apt-get download make=4.3-4.1build2
digest=$(apt-cache show make=4.3-4.1build2 | awk '/^SHA256:/ && !seen++ {print $2}')
printf '%s  %s\n' "$digest" "$file" |sha256sum --check
dpkg-deb -x "$file" .
export PATH="$PWD/usr/bin:$PATH"
CC=clang-17 cmake -S /src/submodules/telegram-ios/third-party/mozjpeg/mozjpeg -B /build/ui-mozjpeg -DCMAKE_MAKE_PROGRAM="$PWD/usr/bin/make" -DENABLE_SHARED=OFF -DENABLE_STATIC=ON -DWITH_SIMD=OFF -DWITH_TURBOJPEG=OFF -DPNG_SUPPORTED=OFF -DCMAKE_POSITION_INDEPENDENT_CODE=ON -DCMAKE_BUILD_TYPE=Release
cmake --build /build/ui-mozjpeg --target jpeg-static -j3
