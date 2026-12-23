# Telegram Loom on Ubuntu ARM64

[Environment setup and build prerequisites](SETUP.md)

I wanted to know how much of the macOS client could run on Linux with the same Loom documents and Swift controllers. I got as far as a read-only client on Ubuntu 24.04 ARM64 under X11. The last window I ran used LoomSplit. I never got the original three chat modules linked into that window.

## What ran

- I signed in by QR code, restarted the app with its saved session, loaded the dialog list and opened message history. The final transport used the Rust MTProto engine with Swift handling Telegram API requests and responses. Earlier experiments in this archive used Python and Telethon.
- I packaged the prototype as a local arm64 deb. Its launcher, QR flow, native helper and renderer ran inside Ubuntu. I used OrbStack and a local VNC connection to view the desktop from macOS.
- I tested the installed renderer with synthetic conversations separately from the account test. On Ubuntu I also checked plural rules, NanoSVG parsing, icon and gift caches, caret scrolling, JPEG thumbnails, invalid Ogg input, tab selection, swipe decisions, layer updates and video encoding. These were component tests. They do not establish visual parity or complete media support.

## Where I stopped

| Target | Last blocking dependency | Why |
| --- | --- | --- |
| ChatListUI | PlatformMac | MacGlassContainer imports AppKit. |
| ChatHeaderPanels | FFMpegBinding | The frame converter and writer use Objective-C Foundation and Apple media types. |
| ChatUI | TdBinding | The group call bridge exposes Objective-C objects to Swift. |

SwiftPM included 91, 20 and 206 original source files respectively. Inclusion in the build plan only verified coverage. LoomNavigation still needs a host for its NSView stage, and the original list and conversation controllers import Cocoa. A working implementation needs window and input handling, fonts, drawing, accessibility and lifecycle integration. I stopped before implementing that shared layer. I did not finish sending messages, calls, media editing, native keychain integration or a complete visual comparison.

## Reading the archive

- The parent checkout is telegram-macos at `44da578e`. I kept the original submodule pins. The PlatformServices edits in this branch are historical. Upstream superseded my approach in [#1620](https://github.com/TelegramMessenger/telegram-macos/pull/1620).
- [headless](headless/) contains the prototype and [deb](headless/deb/) contains the packaging scripts. Start with [native.rs](headless/native.rs), [native.swift](headless/native.swift), [loom-view.py](headless/loom-view.py) and [panels.swift](headless/panels.swift).
- [full-ui](full-ui/) contains the separate attempt to build whole modules from the same source tree. Its scripts prepare an isolated Linux tree and never convert the three modules into a working app by themselves.
- [patches/ios-linux.patch](patches/ios-linux.patch) records the source changes against telegram-ios `99f0824a`. I excluded generated schema data and copied wire fixtures. The earlier preparation scripts under [patches](patches/) show where these inputs came from. The patches overlap. Do not apply them all in sequence.
- [Loom experiments](https://github.com/MakStashkevich/Loom/tree/archive/linux-loom) records the renderer work separately. The Ubuntu prototype used the pinned Loom sources at `7dbdc74c`.

## Reproduction limits

This is a research snapshot. I removed the test container and VM after the experiment. I have not rebuilt the deb from a fresh clone. The scripts assume a disposable working directory with this folder's contents, an `app/` checkout, a sibling `../telegram-macos` checkout with submodule objects, and a prepared compiler container. Some commands expect staged files in `/log`, generated Swift sources, `/work/ios` and binaries under `/build`. The Make helper uses Ubuntu arm64 packages. Read the scripts before running them. Several modify the build tree or start local services.

One isolated check runs without Telegram, Docker or credentials from the repository root.

```sh
cd LinuxPort/headless
python3 -B -m unittest test_catalog
```

Use a dedicated test account if you develop this further. The prototype stores API credentials and session material in local files under `~/.config/telegram-loom` rather than a system keyring. Treat them as secrets. No session files, account data, compiled packages or VM images are included.
