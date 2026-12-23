#!/bin/bash
set -eu
docker exec loom-linux-check bash -ec 'cd /work/full-ui; source env.sh
d=/build/ui-Loom/aarch64-unknown-linux-gnu/debug
swiftc -use-ld=lld -I "$d/Modules" adapters/layer-test.swift "$d"/{LoomCoreAnimation,LoomCoreAnimationCA,LoomGeometry}.build/*.swift.o -o /build/ui-layer-test
readelf -Wl /build/ui-layer-test > /build/ui-layer-test.elf
if grep -E "RWE|RW E" /build/ui-layer-test.elf;then exit 1;fi
/build/ui-layer-test'
