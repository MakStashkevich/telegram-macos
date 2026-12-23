#!/bin/bash
set -euo pipefail
export PATH=/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin
vm=loom-desktop-test
orb start "$vm" >/dev/null
orb -m "$vm" /opt/loom-test/ubuntu-desktop.sh
sock="$HOME/.orbstack/loom-desktop-test.sock"
if ! ssh -S "$sock" -O check "$vm@orb" 2>/dev/null; then
    ssh -M -S "$sock" -o ExitOnForwardFailure=yes -o BatchMode=yes -fNT -L 127.0.0.1:15908:127.0.0.1:5908 "$vm@orb"
fi
orb -m "$vm" sh -c 'cat ~/.config/loom-test/password' | swift -e '
import AppKit
guard let key=readLine()?.trimmingCharacters(in:.whitespacesAndNewlines), key.count==8, key.allSatisfy({$0.isHexDigit}),
      let url=URL(string:"vnc://:\(key)@127.0.0.1:15908"), NSWorkspace.shared.open(url) else {exit(1)}'
