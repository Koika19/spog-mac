# Security and privacy plan / План безопасности и приватности

> Status: design requirements only. The repository does not yet contain an application, and no security testing or audit has been performed.
>
> Статус: пока это требования к проектированию. В репозитории ещё нет приложения; проверка безопасности и аудит не проводились.

## Goal / Цель

Reduce risk through a small attack surface, clear user choices, and minimal data collection. No app can be promised “unhackable” or perfectly secure.

Снижать риски за счёт небольшой поверхности атаки, понятного выбора пользователя и минимального сбора данных. Нельзя обещать, что приложение «невзламываемое» или абсолютно безопасное.

## Requirements / Требования

- **Simple by default.** Core tasks must be understandable without technical knowledge. Explain each permission in plain language before macOS asks for it.
- **Просто по умолчанию.** Базовые действия должны быть понятны без технических знаний. Объяснять каждое разрешение простыми словами до системного запроса macOS.

- **Least privilege.** Prefer App Sandbox and user-selected files. No root/admin helper, disabling SIP, full disk access, Accessibility, screen recording, camera, microphone, or input monitoring unless a specific enabled feature demonstrably requires it.
- **Минимум прав.** Предпочитать App Sandbox и файлы, выбранные пользователем. Не запрашивать root/admin, отключение SIP, полный доступ к диску, Accessibility, запись экрана, камеру, микрофон или мониторинг ввода без конкретной включённой функции и доказанной необходимости.

- **Off means off.** A disabled module does not poll, auto-start, read data, use the network, or keep background helpers running.
- **Выключено значит выключено.** Отключённый модуль не опрашивает систему, не запускается сам, не читает данные, не использует сеть и не оставляет фоновые процессы.

- **Local-first.** No account or telemetry by default. User data is stored locally where possible, with clear export and delete controls. Use the system Keychain for secrets; do not invent cryptography.
- **Сначала локально.** По умолчанию нет аккаунта и телеметрии. Данные по возможности хранятся на устройстве; есть понятные экспорт и удаление. Секреты хранить в системном Keychain; не изобретать собственную криптографию.

- **Sensitive modules are opt-in.** Clipboard history, camera preview, system audio, AI, and integrations require explicit enablement, a visible status, pause/stop, and a clear explanation of what leaves the Mac.
- **Чувствительные модули включаются отдельно.** История буфера, предпросмотр камеры, системный звук, AI и интеграции требуют явного включения, видимого состояния, паузы/остановки и объяснения, что покидает Mac.

- **Imported files are untrusted.** PDF, Office, image, and video parsing must use maintained libraries, size/time limits, safe temporary files, and no macro/script execution. Avoid custom parsers for complex formats. Keep parsing isolated where practical.
- **Импортированные файлы считаются недоверенными.** Для PDF, Office, изображений и видео нужны поддерживаемые библиотеки, ограничения размера/времени, безопасные временные файлы и отсутствие выполнения макросов/скриптов. Не писать собственный сложный парсер. По возможности изолировать обработку.

- **AI sends only selected content.** AI is off by default. Before a request, show the selected text/file excerpt, provider, and destination; never send clipboard history or documents automatically. No provider keys embedded in the app.
- **AI получает только выбранное содержимое.** По умолчанию AI выключен. Перед запросом показать выделенный текст/фрагмент файла, провайдера и адресата; не отправлять историю буфера или документы автоматически. Не встраивать ключи провайдеров в приложение.

- **Supply chain and releases.** Pin and review dependencies; scan secrets; keep a software bill of materials; sign and notarize macOS builds before distribution; document update origin and recovery path. Notarization is not a security guarantee.
- **Зависимости и выпуск.** Фиксировать версии и проверять зависимости; искать секреты; вести SBOM; подписывать и нотариализировать macOS-сборки перед распространением; документировать источник обновлений и восстановление. Нотариализация не гарантирует безопасность.

## Module-specific rules / Правила модулей

| Module / Модуль | Guardrails / Ограничения |
| --- | --- |
| Clipboard / Буфер | Opt-in and off by default; once the user turns it on, the enabled state is remembered in `settings.json` across launches until it is turned off again (there is no silent start beyond the user's own saved choice). History stays in memory only; short configurable retention; pause, clear, and secret exclusions; never transmit to AI automatically. / Отдельное включение, по умолчанию выключен; после включения пользователем состояние запоминается в `settings.json` между запусками до явного выключения. История хранится только в памяти; короткий настраиваемый срок; пауза, очистка и исключения секретов; не передавать AI автоматически. |
| Mirror / Зеркальце | Camera on only after a click; visible preview; no recording, saving, or transmission. / Камера включается только нажатием; видимый предпросмотр; без записи, сохранения и передачи. |
| Equalizer / Эквалайзер | No recording or streaming; ask system-audio permission only while this module is enabled. / Без записи и передачи аудио; разрешение на захват звука запрашивать только при включённом модуле. |
| Document/media editors / Редакторы | Treat every file as hostile input; never run embedded macros or scripts; preserve originals unless the user chooses overwrite. / Считать любой файл потенциально опасным; не запускать макросы и скрипты; сохранять оригинал, пока пользователь явно не выбрал перезапись. |
| Photo / Фото | Local-only ImageIO/CoreGraphics processing, no network and no extra permissions; limits (40 MB file, 64 MP, 24,000 px side) are checked before decoding; source is never overwritten; the exported copy is re-encoded without EXIF/GPS metadata. / Локальная обработка через ImageIO/CoreGraphics, без сети и новых разрешений; лимиты (файл 40 МБ, 64 Мп, сторона 24 000 px) проверяются до декодирования; исходник не перезаписывается; копия кодируется заново без EXIF/GPS. |
| Video / Видео | Local-only AVFoundation processing, no network and no extra permissions; limits (2 GB file, 4 h duration) are checked before export; source is never overwritten; exported copy drops source metadata (title, location); fragment must be at least 0.5 s. / Локальная обработка через AVFoundation, без сети и новых разрешений; лимиты (файл 2 ГБ, длительность 4 ч) проверяются до экспорта; исходник не перезаписывается; из копии удаляются метаданные исходника (название, геолокация); фрагмент — не короче 0,5 с. |
| AI helper / AI-помощник | Explicit per-request consent and content preview; clear data destination and retention policy. / Явное согласие на каждый запрос и предпросмотр содержимого; сообщать адресата и срок хранения. |

## Before any public release / Перед публичным выпуском

1. Threat model and permission review for every enabled module.
2. Dependency/license and secret scans plus reproducible build checks.
3. Test supported macOS versions and any supported Windows/Linux/mobile target separately.
4. Publish supported OS/device matrix, privacy summary, data deletion/export steps, and vulnerability contact.
5. Obtain independent security review proportionate to the data and permissions handled.

1. Модель угроз и проверка разрешений каждого включённого модуля.
2. Проверка зависимостей/лицензий и секретов, воспроизводимости сборки.
3. Отдельные проверки поддерживаемых macOS и любых целевых Windows/Linux/mobile платформ.
4. Опубликовать список систем/устройств, краткое описание приватности, экспорт/удаление данных и канал сообщения об уязвимости.
5. Провести независимую проверку безопасности с учётом данных и прав доступа приложения.

## References / Источники

- [Apple: App Sandbox file access](https://developer.apple.com/documentation/security/accessing-files-from-the-macos-app-sandbox)
- [Apple: Configure the macOS App Sandbox](https://developer.apple.com/documentation/xcode/configuring-the-macos-app-sandbox)
- [Apple: Camera and microphone authorization on macOS](https://developer.apple.com/documentation/bundleresources/requesting-authorization-for-media-capture-on-macos)
- [Apple: Notarize macOS software](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)
