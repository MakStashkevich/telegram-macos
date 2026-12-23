#!/bin/bash
set -eu
cd "$(dirname "$0")"
docker start loom-linux-check >/dev/null
bash prepare-visuals.sh
docker cp catalog.swift loom-linux-check:/tmp/catalog.swift
docker cp loom_catalog.py loom-linux-check:/build/loom_catalog.py
docker cp panels.swift loom-linux-check:/tmp/panels.swift
docker cp shared.py loom-linux-check:/tmp/shared.py
docker cp split.py loom-linux-check:/tmp/split.py
docker exec -i -w /work/Loom/Devkit/desktop loom-linux-check bash -e <<'BUILD'
p=Sources/LoomDesktop/Screen.swift
cp "$p" /tmp/loom-screen-original.swift
cp Sources/LoomDesktop/Mock.swift /tmp/loom-mock-original.swift
for n in main Painter Prelude Theme; do cp Sources/LoomDesktop/$n.swift /tmp/loom-$n.swift; done
trap 'for n in main Painter Prelude Theme; do cp /tmp/loom-$n.swift Sources/LoomDesktop/$n.swift; done; cp /tmp/loom-mock-original.swift Sources/LoomDesktop/Mock.swift; cp /tmp/loom-screen-original.swift "$p"' EXIT
python3 /tmp/split.py
python3 - <<'PY'
from pathlib import Path
p=Path("Sources/LoomDesktop/Screen.swift")
s=p.read_text()
needle='        if let emitted, emitted(name, args) { return }'
assert needle in s
p.write_text(s.replace(needle,'''        if name == "open" || name == "back" || name == "older" || name == "newer" {
            let value = args.first?.text ?? ""
            FileHandle.standardOutput.write(Data(("\\(name):\\(value)\\n").utf8))
            return
        }
'''+needle))
p=Path("Sources/LoomDesktop/Mock.swift")
s=p.read_text()
needle='                        guard let self, let response = self.respond(name, arguments) else { return }'
assert needle in s
p.write_text(s.replace(needle, '''                        if name == "app.activateRow", arguments.count == 2, arguments[1].text == "open" {
                            Desktop.chatList.openLoomRow(arguments[0].text)
                            return
                        }
'''+needle))
PY
export LOOM_HOST_LIBRARY=$PWD/dist/LoomDesktop
CC=clang-17 swift build --disable-index-store --disable-automatic-resolution --scratch-path /build/verified-desktop -Xswiftc -use-ld=lld -j 4 --product LoomDesktop >/tmp/history-host-build 2>&1 || { tail -10 /tmp/history-host-build;exit 1; }
t=/build/verified-desktop/debug/LoomDesktop
readelf -Wl "$t" >/tmp/events.elf
if grep -E 'RWE|RW E' /tmp/events.elf;then exit 1;fi
cp "$t" /build/verified-desktop/debug/LoomSplit.next && mv /build/verified-desktop/debug/LoomSplit.next /build/verified-desktop/debug/LoomSplit
BUILD
