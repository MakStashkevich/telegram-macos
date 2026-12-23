set -eu
d=submodules/telegram-ios/submodules
for p in TelegramCore/SyncCore/SwiftPMGenerated TelegramCore/Sources/State/Core/SwiftPMGenerated Postbox/Sources/SwiftPMGenerated TelegramCore/FlatSerialization/Sources TelegramApi/{Sources,ObjC,Tests}/SwiftPMGenerated; do
mkdir -p "app/$d/$p"
cp -R "../telegram-macos/$d/$p/" "app/$d/$p/"
done
