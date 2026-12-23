# Linux ARM64 — полные цели интерфейса

Используется закреплённый checkout 44da578e и существующий контейнер loom-linux-check с исходниками в /src, портом TelegramCore в /work/ios и Swift 6.2.4. Каталог /work/full-ui содержит отдельные манифесты и Linux-адаптеры. Три целевых каталога Sources доступны по ссылкам на /src. Генераторы Loom запускаются штатными плагинами SwiftPM.

Запуск из linux-loom на подготовленной машине

```sh
bash full-ui/prepare.sh
bash full-ui/build.sh FoundationUtils LoomGlassHosting LoomUI ChatListUI ChatHeaderPanels ChatUI
bash full-ui/test.sh
bash full-ui/check-native.sh
docker exec -i loom-linux-check python3 - <full-ui/modules.py
```

build.sh продолжает сборку после ошибки отдельной цели и возвращает общий ненулевой статус при любом сбое. Результаты отдельных целей смотри в log/ui-<цель>.log. Проверка check-plan.py сверяет исходники с планами SwiftPM. modules.py отдельно вызывает swiftc для диагностики импортов без генераторов SwiftPM. Она использует предыдущие сборки TelegramCore и LoomDesktop. Успешная генерация плана не гарантирует компиляцию или линковку.

## Что сохранено локально

- /work/full-ui включает исходники widget-sandbox, QuickJS, twidget, tgcalls и tg_owt из локальных Git-объектов с ревизиями из checkout. Используется встроенный выбор TWIDGET_HTML_PARSER=gumbo. Двоичный модуль Nova предназначен только для macOS.
- /build/ui-phone-deps содержит шесть распакованных пакетов Ubuntu ARM64 из log/ui-phone-deps.txt. Версии и SHA256 проверяются по локальному индексу APT. Для повторного запуска нужен этот каталог. Пакеты не устанавливались через dpkg. C++-адаптер использует заголовки и библиотеки только в среде сборки.
- Для WebP используется имеющаяся libwebp.so.7 и заголовки из telegram-ios. Отдельная проверка ограничивает декодирование 16 мегапикселями. Скалярный YUV рассчитан на чётные размеры для NV12. Побайтовое совпадение с Accelerate не проверено. Linux-реализация интерфейсов стекла пока не рисует эффекты.
- Новые рабочие каталоги в контейнере — /work/full-ui, /build/full-Chat*, /build/full-LoomUI, /build/full-FoundationUtils, /build/full-StoryStripInput, /build/full-CaptureRegions, /build/full-HeaderStackFacts, /build/ui-*, /build/glass-probe. Тестовые программы — /build/ring-test и /build/yuv-test. Каталоги сессии, /work/ios, /build/core-linux-deps и /build/verified-desktop принадлежат предыдущей сборке.

## Состояние первого прохода

Планы содержат 91 исходный файл ChatListUI, 20 ChatHeaderPanels и 206 ChatUI. Полная компиляция пока останавливается в зависимостях. В последнем прогоне первыми упали TGGifConverter, WidgetSandboxProtocol и ShelfPack соответственно. При отдельной сборке LoomUI требуется QuartzCore в LoomCoreAnimationCA. В каталоге log сохранены ui-ChatListUI.log, ui-ChatHeaderPanels.log, ui-ChatUI.log, ui-LoomUI.log, ui-tests.log и ui-sanitizers.log. Никакой из этих экспериментов не включён в рабочий deb.

### Проверка адаптеров Linux на 44da578e

После prepare.sh и сборки LoomCoreAnimationCA и WidgetSandboxProtocol запустить из linux-loom
```sh
bash full-ui/ffmpeg.sh
bash full-ui/safe-tests.sh shelf
bash full-ui/gif-test.sh
bash full-ui/layer-test.sh
bash full-ui/ubuntu-smoke.sh
```
Для ffmpeg.sh нужен архив imageio-ffmpeg 0.6.0 manylinux2014 aarch64 в log/ui-ffmpeg. Для очистки удалить этот кеш и /build/ui-ffmpeg внутри loom-linux-check. Системные пакеты не устанавливались. Ubuntu-тест запускается во временном каталоге и не меняет установленный deb.

Проверены ShelfPack через оригинальный C++ заголовок, передача слоя виджета, позиция и прозрачность, освобождение слоя и кодирование RGBA в MP4 через FFmpeg. Временные кадры занимают место на диске. Полная отрисовка CALayer и декодирование через IsolatedGifConverter остаются за пределами проверки.

Все 317 оригинальных файлов включены в план. Сборку останавливают SvgCore (Foundation.h), TGModernGrowingTextView (Cocoa.h) и WidgetSandbox (WebKit). В установленном LoomSplit эти модули ещё не подключены.

### Проверка переносимых зависимостей на 44da578e

Команды выполняются из linux-loom. После prepare.sh и сборки LoomLayoutPlans через build.sh запустить

```sh
bash full-ui/check-components.sh
docker exec -i loom-linux-check python3 - <full-ui/platform-audit.py
docker exec -i loom-linux-check python3 - <full-ui/check-plan.py
```

Первая команда собирает зависимости, проверяет типы переносимой части навигации и запускает отдельный тестовый процесс на Ubuntu. Временный каталог удаляется после выхода. Для теста используется Swift runtime установленного пакета. Вход в аккаунт не требуется. Два последних скрипта читают планы SwiftPM после попытки сборки трёх основных целей. Подсчёт импортов включает условный код.

Проверены формы числительных, разбор SVG, повторное использование иконок, сохранение и сброс кеша фона подарков, вычисление прокрутки к курсору, прогрессивный JPEG, формат компактной миниатюры, отказ при некорректном Ogg, выбор раздела и решение о завершении свайпа. Визуальная часть навигации с NSView, показ WebKit, рендеринг подарков, полноценное воспроизведение и запись аудио этими проверками не покрыты. В Linux-сборке нет Keychain, биометрии, редактора Cocoa и автоматической реакции на уведомления Darwin о нехватке памяти. Отдельная проверка зависимостей не заменяет запуск контроллеров.

В контейнере loom-linux-check скрипт jpeg-deps.sh распаковывает make 4.3-4.1build2 в /build/ui-make и собирает статический MozJPEG в /build/ui-mozjpeg. Для очистки после завершения сборок можно удалить эти каталоги, /build/ui-components, /build/ui-components.elf и каталоги /build/ui-{jpeg,opus,libopus,editor,NumberPluralization,Svg,UniqueGiftRenderer,TelegramIconsTheme}. Пакеты apt в Ubuntu и контейнере не устанавливались. Заголовки Opus и исходники кодека взяты из OpusKit закреплённого дерева. Изменения SwiftPM применяются к /work/full-ui. Установленный .deb не меняется.

В дереве сборки используется уже перенесённый /work/ios/third-party/lean-runtime с системной libuv. Отдельная проверка LeanUV прошла, её кеш лежит в /build/ui-linux-uv. Для ChatListUI подтверждена ошибка импорта AppKit в MacGlassContainer.swift. Для ChatHeaderPanels и ChatUI подтверждены ошибки Objective-C Foundation в FFMpegBinding и TdBinding. Отдельная сборка LoomNavigation останавливается на GlassLensAnimation.swift. Оба ChatListController.swift и ChatController.swift используют Cocoa. Успешная проверка логики навигации не означает, что LoomNavigation или окно собраны.
