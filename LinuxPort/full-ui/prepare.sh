#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
test "$(git -C app rev-parse HEAD)" = 44da578e320bdba68e589c8db05a83809f8e3d36
c=loom-linux-check
for dep in widget-sandbox twidget;do
 rev=$(git -C app rev-parse HEAD:third-party/$dep)
 git --git-dir="../telegram-macos/.git/modules/third-party/$dep" archive "$rev" |docker exec -i "$c" bash -ec "mkdir -p /work/full-ui/third-party/$dep; tar xf - -C /work/full-ui/third-party/$dep"
done
quick=packages/ios/Sources/CQuickJS/quickjs
repo=../telegram-macos/.git/modules/third-party/widget-sandbox
rev=$(git --git-dir="$repo" rev-parse "$(git -C app rev-parse HEAD:third-party/widget-sandbox):$quick")
git --git-dir="$repo/modules/$quick" archive "$rev" |docker exec -i "$c" tar xf - -C "/work/full-ui/third-party/widget-sandbox/$quick"
rev=$(git -C app rev-parse HEAD:submodules/tgcalls)
git --git-dir=../telegram-macos/.git/modules/submodules/tgcalls archive "$rev" |docker exec -i "$c" bash -ec 'd=/work/full-ui/submodules/tgcalls; if test -L "$d";then unlink "$d";fi; mkdir -p "$d"; tar xf - -C "$d"'
docker cp full-ui/RingBuffer.c "$c:/work/full-ui/RingBuffer.c"
docker cp full-ui/ring-test.c "$c:/work/full-ui/ring-test.c"
docker exec -i "$c" python3 - <full-ui/prepare.py
docker exec -i "$c" bash -ec 'python3 - >/work/full-ui/submodules/telegram-ios/submodules/RingBuffer/include/RingBuffer/RingBuffer.h' <full-ui/ring-header.py
docker exec "$c" bash -ec 'cd /work/full-ui/submodules/telegram-ios/submodules/RingBuffer
clang -Wall -Werror -Iinclude RingBuffer.c /work/full-ui/ring-test.c -o /build/ring-test
/build/ring-test
swift build --scratch-path /build/ui-RingBuffer --disable-automatic-resolution --disable-index-store'
docker cp full-ui/webp/. "$c:/work/full-ui/submodules/libwebp"
docker exec "$c" bash -ec 'cd /work/full-ui/submodules/libwebp
ln -sfn /src/submodules/telegram-ios/third-party/webp/libwebp/src/webp Sources/CWebP/webp'
docker cp full-ui/YUV.c "$c:/work/full-ui/submodules/telegram-ios/submodules/YuvConversion/YUV.c"
docker cp full-ui/yuv-test.c "$c:/work/full-ui/yuv-test.c"
docker exec "$c" bash -ec 'cd /work/full-ui/submodules/telegram-ios/submodules/YuvConversion
clang -Wall -Werror -IPublicHeaders YUV.c /work/full-ui/yuv-test.c -o /build/yuv-test
/build/yuv-test
swift build --scratch-path /build/ui-YuvConversion --disable-automatic-resolution --disable-index-store'
docker exec -i "$c" bash -s <full-ui/phone-deps.sh
docker cp full-ui/phone/. "$c:/work/full-ui/submodules/telegram-ios/submodules/libphonenumber"
docker cp full-ui/env.sh "$c:/work/full-ui/env.sh"
rev=$(git -C app rev-parse HEAD:submodules/tg_owt)
git --git-dir=../telegram-macos/.git/modules/submodules/tg_owt archive "$rev" |docker exec -i "$c" bash -ec 'mkdir -p /work/full-ui/owt; tar xf - -C /work/full-ui/owt'
docker exec "$c" bash -ec '
cd /work/full-ui
mkdir -p owt/src/third_party submodules/tgcalls/SharedHeaders
ln -sfn /work/full-ui/owt/src submodules/tgcalls/SharedHeaders/webrtc
ln -sfn /work/full-ui/owt/deps/abseil-cpp owt/src/third_party/abseil-cpp
ln -sfn /work/full-ui/owt/deps/libyuv/third_party/libyuv owt/src/third_party/libyuv
sed -i "s/WEBRTC_MAC/WEBRTC_LINUX/g;s/exclude: \[/exclude: [\"SharedHeaders\", /" submodules/tgcalls/Package.swift'
bash full-ui/adapters.sh
