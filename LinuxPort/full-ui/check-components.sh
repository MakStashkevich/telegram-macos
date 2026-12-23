#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
docker exec -i loom-linux-check bash -es <<'BUILD'
cd /work/full-ui
source env.sh
export TWIDGET_HTML_PARSER=gumbo
build() {
    swift build --package-path "$1" --target "$2" --scratch-path "/build/ui-$3" --disable-automatic-resolution -j 3
}
for name in TelegramIconsTheme UniqueGiftRenderer Svg NumberPluralization;do
    build "packages/$name" "$name" "$name"
done
build third-party/widget-sandbox WidgetSandbox widget
ios=submodules/telegram-ios/submodules
build "$ios/TelegramUI/Components/RichTextEditor" RichTextEditorCore editor
build "$ios/OpusBinding/Kit" COpus libopus
build "$ios/OpusBinding" OpusBinding opus
build submodules/Mozjpeg Mozjpeg jpeg
BUILD
bash full-ui/components.sh
