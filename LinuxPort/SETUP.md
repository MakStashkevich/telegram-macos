# Recreating the Linux port workspace

I used Apple Silicon, OrbStack, a Swift compiler container and a separate Ubuntu 24.04 ARM64 desktop. I kept the original dependency revisions. The read-only prototype ran before I removed those machines. I have not reproduced the full build from a clean clone. This guide lists the inputs, the checks that can run independently and the gaps in the archived scripts.

## 1. Check out the sources

Use an empty working directory. Install Git, Python 3 and Bash. On macOS I also used Xcode 27.3, the Metal toolchain, Homebrew, Rust through rustup and a Docker-compatible runtime.

```sh
git clone --branch archive/linux-loom --single-branch https://github.com/MakStashkevich/telegram-macos.git archive
git clone --branch archive/linux-loom --single-branch https://github.com/MakStashkevich/Loom.git loom-experiments
git -C loom-experiments apply --check Experiments/linux-loom/metal-pages.patch
(cd archive/LinuxPort/headless && python3 -B -m unittest test_catalog)
```

The Metal experiments are optional. Keep the Linux build on the original engine. The scripts use a separate source checkout because they verify the exact upstream commit.

```sh
mkdir linux-loom
cp -R archive/LinuxPort/. linux-loom/
git clone --local archive telegram-macos
git -C telegram-macos checkout --detach 44da578e320bdba68e589c8db05a83809f8e3d36
git -C telegram-macos remote set-url origin https://github.com/TelegramMessenger/telegram-macos.git
git -C telegram-macos submodule update --init --recursive
git clone --local telegram-macos linux-loom/app
git -C linux-loom/app checkout --detach 44da578e320bdba68e589c8db05a83809f8e3d36
git -C linux-loom/app remote set-url origin https://github.com/TelegramMessenger/telegram-macos.git
git -C linux-loom/app submodule update --init --recursive
cp -R archive/packages/PlatformServices/. linux-loom/app/packages/PlatformServices/
git -C linux-loom/app/submodules/telegram-ios apply --check ../../../patches/ios-linux.patch
```

The archived preparation scripts read Git objects from `../telegram-macos/.git/modules`. Keep that directory as an independent clone. A linked worktree has a .git file. Check that the submodule objects exist before running any build commands.

| Component | Revision |
| --- | --- |
| telegram-macos | 44da578e |
| packages/Loom | 7dbdc74c |
| telegram-ios | 99f0824a |
| Rust MTProto engine | 21baadcd |
| GPUI | f70e01d8 |

## 2. Prepare the host and Linux tools

For the macOS reference build I used the following tools. Skip this section for the catalog test.

```sh
brew install ninja meson nasm yasm zlib automake autoconf m4 cmake openssl@3 libtool pkgconf
xcodebuild -runFirstLaunch
xcodebuild -downloadComponent MetalToolchain
```

Install OrbStack and enable Docker. Check that the Docker context points at a disposable local environment. The original build used Swift 6.2.4 in a swift:6.2-noble ARM64 image. A tag may change over time.

- [start.sh](start.sh) creates loom-linux-check, mounts app read-only at /src and mounts log at /log. Create the log directory first. [setup.sh](setup.sh) installs the initial compiler, X11, Vulkan and Rust dependencies. Inspect it before use.
- I also used libuv1-dev, clang-17, binutils, lld and Python 3 in the container. [jpeg-deps.sh](full-ui/jpeg-deps.sh) expects the Ubuntu arm64 make package. [ffmpeg.sh](full-ui/ffmpeg.sh) checks a local imageio-ffmpeg 0.6.0 arm64 wheel. See the [component notes](full-ui/README.md) for scratch paths.
- Generate TelegramApi, SyncCore, FlatSerialization and Postbox sources in the pinned macOS tree before using [generated.sh](generated.sh). Keep generated files out of Git.

## 3. What still requires manual preparation

I used isolated trees under /work/ios, /work/Loom and /work/full-ui. The [iOS patch](patches/ios-linux.patch) is a source snapshot. It omits generated schema data and copied fixtures. Review [the schema preparation script](patches/native-tl/tlprep.py) for the corresponding C inputs. Earlier patches overlap the snapshot. Do not apply every patch in sequence.

The historical scripts expect helper files staged in /log, a built LinuxDialogs executable, the Rust engine and the desktop runtime under /build. There is no single bootstrap command that recreates all of those artifacts. [The deb builder](headless/deb/build.sh) assumes they already exist. The full UI build is a separate experiment that stops at Apple-only dependencies. See [the status report](README.md).

## 4. Ubuntu desktop

I used an OrbStack machine named loom-desktop-test, with X11, XFCE, TigerVNC, dbus-x11, xdotool, x11-utils, scrot, Mesa Vulkan, Python 3, python3-tk, qrencode, patchelf and fonts-noto-color-emoji. The complete package runtime dependency list is in [package.sh](headless/deb/package.sh). The viewer scripts assume a local-only VNC server and SSH forwarding. They cannot create a fresh configured desktop by themselves.

If you build a local package, inspect it with dpkg-deb before installation. Use a disposable user and your own Telegram API credentials. Keep the session and environment files private. Removing the application does not revoke a Telegram session. Revoke test sessions in Telegram Settings → Devices and remove the disposable environment when done.
