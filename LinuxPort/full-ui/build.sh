#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
docker exec -i loom-linux-check bash -s -- "$@" <<'BUILD'
cd /work/full-ui/packages
source /work/full-ui/env.sh
export TWIDGET_HTML_PARSER=gumbo
export CC=clang-17
status=0
for t in "$@"; do
 p=$t
 case $t in LoomGlassHosting|LoomUI|LoomNavigation|LoomGeometry|LoomLayoutPlans|LoomCoreAnimation*) p=Loom;; esac
 if swift build --package-path "$p" --target "$t" --disable-automatic-resolution --disable-build-manifest-caching --disable-index-store -Xcc -USQLCIPHER_CRYPTO_CC -Xcc -DSQLCIPHER_CRYPTO_OPENSSL -Xlinker -lcrypto --scratch-path /build/ui-$p -j 3 >"/log/ui-$t.log" 2>&1;then echo "$t OK";else status=1; echo "$t failed"; grep -m2 'error:' "/log/ui-$t.log"|cut -c1-220;fi
done
exit "$status"
BUILD
