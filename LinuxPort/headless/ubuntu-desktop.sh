#!/bin/bash
set -eu
umask 077
cd "$HOME"
export DISPLAY=:8
export XDG_RUNTIME_DIR=/run/user/$(id -u)
if ! test -d "$XDG_RUNTIME_DIR"; then export XDG_RUNTIME_DIR="$HOME/.cache/loom-run"; mkdir -p "$XDG_RUNTIME_DIR"; fi
mkdir -p .config/loom-test .local/share/applications Desktop
if ! test -e .config/loom-test/password; then
    python3 -c 'import secrets; print(secrets.token_hex(4))' >.config/loom-test/password
fi
tigervncpasswd -f <.config/loom-test/password >.config/loom-test/vnc
export XAUTHORITY="$HOME/.config/loom-test/Xauthority"
touch "$XAUTHORITY"
if ! xdpyinfo >/dev/null 2>&1; then
    xauth -f "$XAUTHORITY" add :8 . "$(mcookie)"
    nohup Xtigervnc :8 -auth "$XAUTHORITY" -localhost yes -SecurityTypes VncAuth -PasswordFile "$HOME/.config/loom-test/vnc" -geometry 1440x960 -depth 24 -AlwaysShared -AcceptCutText=0 -SendCutText=0 -rfbport 5908 -nolisten tcp </dev/null >.config/loom-test/x.log 2>&1 &
    for i in {1..50}; do xdpyinfo >/dev/null 2>&1 && break; sleep .1; done
    xdpyinfo >/dev/null
fi
if ! pgrep -u "$(id -u)" -x xfce4-session >/dev/null; then
    nohup dbus-run-session -- startxfce4 </dev/null >.config/loom-test/xfce.log 2>&1 &
    sleep 4
fi
if ! pgrep -u "$(id -u)" -x LoomSplit >/dev/null; then
    nohup /usr/bin/telegram-loom </dev/null >.config/loom-test/app.log 2>&1 &
fi
