set -eu
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends libfontconfig-dev libwayland-dev libx11-xcb-dev libxcb-randr0-dev libxcb-xfixes0-dev libxkbcommon-dev libxkbcommon-x11-dev mesa-vulkan-drivers pkg-config xvfb xauth xdotool fonts-dejavu-core curl python3 git clang cmake libssl-dev libsqlite3-dev libvulkan1 vulkan-tools x11-utils
curl --proto '=https' -sSf https://sh.rustup.rs -o /tmp/rustup.sh
sh /tmp/rustup.sh -y --profile minimal
. /root/.cargo/env
rustc -V
