#!/bin/bash
set -eu
docker exec -i loom-linux-check bash -es -- "$@" <<'RUN'
cd /work/full-ui
source env.sh
export LOOM_FFMPEG=/build/ui-ffmpeg/ffmpeg
for test in "$@"; do
 case "$test" in
  gif) p=packages/TGGifConverter;;
  shelf) p=submodules/telegram-ios/submodules/Utils/ShelfPack;;
  *) exit 2;;
 esac
 dir=/build/ui-$test
 swift build --build-tests -Xswiftc -use-ld=lld --package-path "$p" --scratch-path "$dir" -j 3
 for exe in "$dir"/aarch64-unknown-linux-gnu/debug/*.xctest;do
   readelf -Wl "$exe" > "$dir/test.elf"
   if grep -E 'RWE|RW E' "$dir/test.elf";then exit 1;fi
   "$exe"
 done
done
RUN
