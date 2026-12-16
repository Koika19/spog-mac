# Дневник и передача контекста / Project diary and handoff

**Обновлено / Updated:** 2026-12-15  
**Проект / Project:** Spog Mac — `Koika19/spog-mac`  
**Для следующего чата / For the next chat:** начни с этого файла, затем прочитай [AGENTS.md](AGENTS.md), [PRODUCT_BRIEF.md](PRODUCT_BRIEF.md), [FEATURE_ROADMAP.md](FEATURE_ROADMAP.md), [MARKET_RESEARCH.md](MARKET_RESEARCH.md) и [TASKS.md](TASKS.md). Не считай пожелания или незапущенные проверки готовой работой.

**Next chat:** start here, then read the linked project files. Do not treat wishes or unrun checks as completed work.

## Суть / Purpose

Владелец хочет построить доступное, хорошо продуманное семейство приложений **Spog**; этот репозиторий — **Spog Mac**. Амбиция — международный коммерчески успешный продукт, но популярность, выручка и превосходство над рынком ничем пока не подтверждены. Сначала исследовать повторяющуюся задачу, выбрать узкий сценарий, сделать проверяемый прототип и только потом расширять приложение.

The owner wants an affordable, carefully designed **Spog** app family; this repository is **Spog Mac**. Global commercial success is an ambition, not an established result. First find a recurring problem, choose one narrow workflow, validate a prototype, then expand.

## Решения владельца / Owner decisions

- Имя семейства — **Spog**, имя этого продукта — **Spog Mac**. Иконка, созданная для первого этапа, подходит временно; позднее её можно заменить. / Family name: **Spog**; this app: **Spog Mac**. The first icon is approved temporarily and can change later.
- Не упоминать в публичном README, описаниях, Issues/PR никакой источник идеи, связанный с другом владельца. Публично описывать только собственный продукт. / Do not mention the friend's reference product or source of inspiration in public material; describe Spog on its own.
- Все пользовательские тексты и важные проектные пояснения — по-русски и по-английски. / User-facing text and important project explanations should be in Russian and English.
- Приложение должно быть модульным: настройки позволяют выключать ненужные возможности. Малый размер/низкое потребление — цель, а не пока что измеренный результат. / The app should be modular, with settings to disable unwanted features. Small size and low resource use are goals, not measured claims.
- Поддержка старых Mac — обязательное направление. Сначала выяснять реальный минимальный macOS/железо; отдельные функции могут иметь более высокий минимум. / Older Macs are a core goal. Verify actual OS/hardware minimums; some features may need newer systems.
- ИИ — простой необязательный помощник, никак не влияющий на idle-производительность и подключение. Запускать только по прямому действию пользователя; выключать через настройки. / AI is a simple optional helper; no idle performance or network impact. Run only on an explicit user action and allow disabling it.
- Разработка выполняется настроенными агентами. Основной чат только организует работу, проверяет фактическое состояние и не выдаёт план за код. / Configured agents do implementation; the coordinating chat routes work and reports evidence, never plans as finished code.
- Для разработки использовать только провайдеры/квоты, уже разрешённые активной автоматизацией; никаких платных fallback, автопополнения или секретов в коде. / Use only providers/quotas already permitted by the active automation; no paid fallback, auto top-ups, or secrets in source.

## Запрошенные возможности / Requested feature set

Это пожелания, не обещание релиза и не доказательство спроса. Подробный приоритет/сложность — в [FEATURE_ROADMAP.md](FEATURE_ROADMAP.md).

These are requests, not a release promise or proof of demand. See the roadmap for priority and complexity.

1. Таймер фокуса с гибкими рабочими/короткими перерывами, таймер задач и напоминания о перерыве для глаз; Pomodoro — необязательный пресет. Не заявлять, что один интервал научно лучший; не обещать улучшение зрения. / Flexible focus and task timers plus eye-rest reminders; Pomodoro is an optional preset, not a scientifically best cycle. Make no eyesight-improvement claims.
2. Почасовой планер, календарь и заметки в духе Obsidian: локальные записи, Markdown, папки/теги, поиск; не копировать чужое оформление или реализацию. / Hourly planner, calendar, and Obsidian-like notes: local notes, Markdown, tags/folders, search; no copying another product's design or implementation.
3. Простые Mac-утилиты, упрощающие действия, привычные на Windows; сначала выяснить точный workflow и аналоги, а не выпускать длинный список кнопок. / Simple Mac utilities for workflows that feel easier on Windows; identify exact workflows and alternatives before implementation.
4. Мышь и Mission Control: remapping кнопок, жесты/Spaces/команды окон и удобные настройки — как категории функций, не копия Mac Mouse Fix / Mission Control Plus. / Mouse and Mission Control utilities: button remapping, gestures/Spaces/window commands and clear settings, as an original implementation.
5. Мини-зеркальце для камеры: отдельное компактное окно или вырез/island там, где он есть; на Mac без выреза — обычное плавающее окно. Камера запускается только по нажатию; без записи и отправки видео. / On-demand camera mirror in a compact window/island where available; floating window on Macs without a notch. No recording or video upload.
6. Фоновые рабочие звуки и личный DJ/плейлист по настроению/задаче, локальные файлы и таймер; лицензии проверить. / Background work sounds and a personal mood/task playlist using local files and a timer; verify licenses.
7. Эквалайзер с пресетами, выбираемыми для конкретных приложений (например Deezer), и немедленным bypass. Техническую возможность и старые macOS не считать решёнными, пока не выполнен отдельный proof-of-concept. / Equalizer presets assignable to specific apps (for example Deezer), with immediate bypass. Treat technical feasibility and older macOS as unresolved until a separate proof-of-concept.
8. Дополнительные утилиты должны подключаться отдельными отключаемыми модулями. / Every additional utility should be an independently disableable module.

## Языки / Languages

Владелец просит добавить в продукт турецкий, армянский, французский, немецкий, португальский, испанский, японский, китайский и корейский. Сохранять русский и английский. Целевая карта: `tr`, `hy`, `fr`, `de`, `pt-BR`, `pt-PT`, `es-ES`, `es-419`, `ja`, `zh-Hans`, `zh-Hant`, `ko`; проверить добавление `it` и `pl` как следующей разумной волны. См. критерии качества в roadmap; не называть переводы готовыми без проверки носителями языка.

The owner requested Turkish, Armenian, French, German, Portuguese, Spanish, Japanese, Chinese, and Korean, while retaining Russian and English. Target locale identifiers and quality gates are listed in the roadmap; Italian and Polish are candidates for the next wave.

## Очерёдность / Ordered work

1. Сверить конкурентное поле, целевую группу, MVP-кандидатов, старые версии macOS и системные API; исправить в документах противоречие «не писать код» vs. возможность прототипа. / Research competitors, target users, MVP candidates, old macOS and system APIs; align docs on prototype vs. full implementation.
2. Дать агентам первую ограниченную задачу Spog: короткий evidence-based приоритет, поддерживаемая матрица ОС/железа и самый простой прототип оболочки/основного сценария; отдельная независимая проверка и черновой PR, только если текущая облачная среда действительно может писать в этот репозиторий. / Give agents a bounded first Spog task: evidence-based priority, OS/hardware matrix, and simplest shell/core-workflow prototype; independent review and draft PR only if the current cloud can write this repository.
3. Выбрать один MVP-сценарий по подтверждённым сигналам и владельцу; только после этого добавлять реальные модули и измерять idle-ресурсы. / Choose one MVP from evidence and owner input before building modules; measure idle use.
4. Проложить локализацию в коде и переводить стабильный сценарий волнами из списка. / Add localization infrastructure and translate a stable workflow in waves.
5. Далее идти по FEATURE_ROADMAP: простые локальные функции → системы мыши/окон и clipboard → сложный EQ → AI. / Then follow the roadmap from simple local features to mouse/windows and clipboard, complex EQ, then AI.

## Дневник запусков / Run log

### 2026-12-16 — запускаемый .app и роли агентов / Launchable .app and agent roles

**Задача / Task:** сделать Spog Mac реально запускаемым приложением и настроить работу моделей по ролям. / Make Spog Mac an actually launchable app and set up role-based model work.

**Роли и модели / Roles and models:**

- Координация, реализация, проверки: `opencode/deepseek-v4.1-flash-free`. / Coordination, implementation, checks: `opencode/deepseek-v4.1-flash-free`.
- Независимое ревью: `opencode/mimo-v2.6-flash-free` (`OK` в пробе, цена 0/0 в каталоге). Вердикт: **approve with fixes**; найдена реальная дыра в правах агентов, исправлена. / Independent review: `opencode/mimo-v2.6-flash-free` (probe returned `OK`, catalog price 0/0). Verdict: **approve with fixes**; it found a real permissions gap, which was fixed.
- Пропущены из-за `Free usage limit reached`: `opencode/flint-v1.1-free`, `opencode/subq-savant-1.4-free`. Повторы не выполнялись. / Skipped on `Free usage limit reached`: `opencode/flint-v1.1-free`, `opencode/subq-savant-1.4-free`. No retries.
- GigaChat, GPT/Codex, OpenRouter, Gemini, Copilot не использовались. / GigaChat, GPT/Codex, OpenRouter, Gemini, Copilot were not used.

**Что изменено / Changed:**

- `scripts/build_app.sh` — сборка `build/Spog Mac.app`: release-бинарник, Info.plist, `AppIcon.icns` через `sips`/`iconutil`, очистка xattr и ad-hoc подпись с проверкой.
- `.gitignore` — `build/` исключён.
- `README.md` — инструкции сборки/запуска и предупреждение про `BackgroundOnly` и ad-hoc подпись.
- `.opencode/agents/reviewer.md`, `.opencode/agents/researcher.md` — роли только для чтения: `shell *` запрещён, разрешены только `git diff/log/show/status/rev-parse`, `edit *` и `execute *` запрещены. Повторная проверка той же моделью подтвердила исправление: `FIXED` по всем пунктам, новых блокеров нет.
- `docs/AGENT_WORKFLOW.md` — роли, правила и проверенная доступность моделей на 2026-12-16.

**Проверки / Checks:**

- `swift test` — 5 тестов, 0 ошибок (macOS 27.3, Xcode 27.2, Swift 6.4.2, arm64).
- Чистая сборка `scripts/build_app.sh release` — успех; `plutil -lint` Info.plist — OK; `codesign --verify --deep --strict` сразу после подписи — valid, `Identifier=com.koika19.spog-mac`.
- После `open "build/Spog Mac.app"`: `lsappinfo` показывает `bundleID="com.koika19.spog-mac"` и foreground; CoreGraphics находит окно layer 0. Голый бинарник до этого был `BackgroundOnly` без bundle ID.
- Окну добавлены `.defaultSize(width: 900, height: 520)`, `.defaultPosition(.center)` и `.windowResizability(.contentMinSize)`: сразу после чистого запуска окно было 894×520. API подтверждены по SDK как macOS 13.0+; микро-ревью той же независимой моделью — `approve`, замечаний нет.
- **Ограничение среды / Environment limit:** позже в этой же сессии новые GUI-процессы начали запускаться без соединения с WindowServer (`lsappinfo` показывает `!cgsConnection`), и окно становилось placeholder ~113×119. Это не падение приложения (процесс жив, `type="Foreground"`) и не воспроизводилось при первых запусках. Требуется проверка на обычном рабочем Mac; до неё нельзя утверждать, что окно всегда отображается корректно.
- Замечание ревью: папка синхронизируется, и Finder/iCloud заново добавляет xattrs после подписи, поэтому строгая проверка может позже падать на `detritus not allowed`. Локальный запуск работает; это записано в README.

**Checks (English):**

- `swift test` ran 5 tests with 0 failures (macOS 27.3, Xcode 27.2, Swift 6.4.2, arm64).
- Clean `scripts/build_app.sh release` succeeded; `plutil -lint` OK; `codesign --verify --deep --strict` valid right after signing, `Identifier=com.koika19.spog-mac`.
- After `open`, `lsappinfo` reports `bundleID=com.koika19.spog-mac` and foreground; CoreGraphics finds a layer-0 window. The bare binary was `BackgroundOnly` with no bundle ID.
- Window modifiers `.defaultSize(900×520)`, `.defaultPosition(.center)`, `.windowResizability(.contentMinSize)` produced an 894×520 window right after a clean launch. The SDK confirms all three are macOS 13.0+; a micro-review by the same independent model returned `approve` with no issues.
- **Environment limit:** later in the same session, new GUI processes began launching without a WindowServer connection (`lsappinfo` reports `!cgsConnection`), and the window became a ~113×119 placeholder. The app did not crash (the process is alive and `type="Foreground"`), and this did not happen on the first launches. Verify on a normal working Mac; until then, do not claim the window always renders correctly.
- Synced-folder xattrs can make strict `codesign` verification fail later (`detritus not allowed`); local launch still works and this is documented in README.

**Не проверено / Unverified:** Intel, реальная macOS 13, нотаризация, клики по интерфейсу (нет разрешения Accessibility), сценарий с настоящими студентами, спрос и цена. / Intel, real macOS 13, notarization, UI clicks (no Accessibility permission), a workflow with actual students, demand, and pricing.

**Ссылки / Links:** ветка `codex/macos-ci-verification-2026-12-16`, черновой PR [#6](https://github.com/Koika19/spog-mac/pull/6). / Branch `codex/macos-ci-verification-2026-12-16`, draft PR [#6](https://github.com/Koika19/spog-mac/pull/6).

### 2026-12-16 — macOS-проверка и статус документации / macOS verification and status accuracy

**Задача / Task:** сверить реальное состояние `Koika19/spog-mac`, проверить macOS-сборку и привести документацию/CI в соответствие с фактами. / Verify the real state of `Koika19/spog-mac`, check the macOS build, and align docs/CI with the facts.

**Роли и модели / Roles and models:**

- Координация и изменение файлов: `opencode/deepseek-v4.1-flash-free` (каталог OpenCode: цена входа/выхода 0 USD за млн токенов). / Coordination and edits: `opencode/deepseek-v4.1-flash-free` (OpenCode catalog: 0 USD per million input/output tokens).
- Независимое ревью: попытка с `opencode/flint-v1.1-free` завершилась ошибкой провайдера `Free usage limit reached`. Ревью другой моделью **не выполнено**; запрос не повторялся. / Independent review: an attempt with `opencode/flint-v1.1-free` returned `Free usage limit reached`. Review by another model was **not completed**, and the request was not repeated.
- GigaChat API, GPT/Codex, OpenRouter, Gemini, Copilot и другие провайдеры не использовались; в OpenCode настроен только провайдер `opencode`. / GigaChat API, GPT/Codex, OpenRouter, Gemini, Copilot and other providers were not used; only the `opencode` provider is configured in OpenCode.

**Изменённые файлы / Changed files:**

- `README.md` — статус заменён на фактический: прототип в `Sources/`, локальная macOS-проверка, неподтверждённые Intel/macOS 13.
- `TASKS.md` — задача 1 переведена в «In progress» с блоком наблюдённого состояния.
- `.github/workflows/swift-ci.yml` — macOS-джоба переведена с `macos-15-intel` на `macos-15` (arm64); причина и непроверенный Intel указаны в комментарии.
- Ветка: `codex/macos-ci-verification-2026-12-16`. Черновой PR: [#6](https://github.com/Koika19/spog-mac/pull/6). Не слит. / Branch `codex/macos-ci-verification-2026-12-16`; draft PR [#6](https://github.com/Koika19/spog-mac/pull/6), not merged.

**Проверки / Checks:**

- `swift build` — успех; `swift test` — 5 тестов, 0 ошибок. Окружение: macOS 27.3, Xcode 27.2, Swift 6.4.2, arm64. / `swift build` passed; `swift test` ran 5 tests with 0 failures (macOS 27.3, Xcode 27.2, Swift 6.4.2, arm64).
- YAML workflow разобран Ruby/Psych без ошибок; джобы: `core-tests` → `ubuntu-latest`, `test` → `macos-15`. / The workflow YAML parsed without errors; jobs: `core-tests` → `ubuntu-latest`, `test` → `macos-15`.
- CI `main` #49644349982: Linux `core-tests` прошёл, macOS `test` — «The job was not acquired by Runner of type hosted» (инфраструктура). / CI `main` #49644349982: Linux `core-tests` passed; macOS `test` failed to acquire a hosted runner (infrastructure).
- Повторная проверка на `macos-15` в PR #6, run #49761610095: джоба `test` отменена через 15 мин без runner'а; аннотация «Due to capacity constraints, jobs targeting macOS arm64 runners may experience longer queue times». Смена метки не помогла — блокер на стороне доступности hosted macOS runner'ов. / Retry on `macos-15` in PR #6, run #49761610095: the `test` job was cancelled after 15 min without a runner, with “Due to capacity constraints, jobs targeting macOS arm64 runners may experience longer queue times”. Changing the label did not help; the blocker is hosted macOS runner availability.

**Не подтверждено / Unverified:** Intel, реальная macOS 13 и старше, доступность интерфейса, сценарий с настоящими студентами, спрос и цена. Успешный облачный macOS-прогон появится только после выполнения новой джобы на `macos-15`. / Intel, real macOS 13 and older, accessibility, a workflow with actual students, demand, and pricing. A successful cloud macOS run exists only after the new `macos-15` job completes.

**Следующее действие владельца / Next owner action:** проверить черновой PR #6 и результат его CI; при необходимости разрешить независимое ревью другой моделью с доступной квотой. / Review draft PR #6 and its CI result; if needed, allow independent review by another model with available quota.

### 2026-12-15 — зафиксирован запрос владельца / owner request recorded

- README оформлен с временной иконкой; добавлены roadmap и переносимый дневник. В очереди создана первая задача агентам [#1](https://github.com/Koika19/spog-mac/issues/1). Это настройка проекта, не факт реализации продукта. / README was styled with the temporary icon; roadmap and handoff diary added; agent task #1 opened. This is setup, not an app implementation.

- Владелец попросил ранжировать возможности по ценности/сложности, завести переносимый дневник контекста и запустить облачных агентов. Дополнительно попросил таймеры продуктивности и упражнения/напоминания для глаз. / Owner asked for a priority/effort sequence, this portable context diary, and for the agents to start after configuration.
- Создана поэтапная очередь: оболочка; фокус-таймеры и перерывы; планер/заметки; локализация; звуки/DJ; зеркальце; мышь/Mission Control; буфер; EQ; AI. Перерывы гибкие, Pomodoro необязателен. / A phased roadmap records the requested modules, privacy, older Macs, and locales.
- **Не выполнено на момент записи:** приложение не реализовано, языки в интерфейсе не подключены, ни одна функция не протестирована, спрос и цена не подтверждены. / **Not done yet:** no app implementation, no in-app translations, no feature tests, and no validated demand/pricing.
- **Проверенный технический риск:** Apple демонстрирует захват системного звука через Core Audio Process Taps на macOS 14.2+; API требует системного разрешения и объяснения в `NSAudioCaptureUsageDescription`. Старые версии требуют отдельной проверки. См. [Apple: Core Audio taps](https://developer.apple.com/documentation/CoreAudio/capturing-system-audio-with-core-audio-taps). / Apple’s sample uses Core Audio Process Taps on macOS 14.2+ and requires permission and an `NSAudioCaptureUsageDescription`; older macOS needs a separate feasibility check.
- **Проверенная оговорка о таймерах:** обзор исследований микроперерывов нашёл небольшое улучшение бодрости/усталости, но не статистически значимое общее улучшение производительности; нет оснований навязывать один «лучший» цикл. [Обзор 2022](https://pmc.ncbi.nlm.nih.gov/articles/PMC9432722/). AAO говорит, что 20-20-20 может помочь при симптомах цифрового напряжения, но глазные упражнения обычно не лечат заболевания и не улучшают нечёткость зрения ([AAO](https://www.aao.org/eye-health/tips-prevention/what-is-eye-strain)). В интерфейсе использовать только напоминания о перерыве, без медицинских обещаний.
- **Следующий результат:** агентский запуск должен подтвердить, что он видит этот репозиторий и способен открыть черновой PR именно сюда. Не считать успешный запуск агентского чата доказательством написанного/проверенного кода. / **Next:** verify the agent run can access this repository and open a draft PR here. A chat starting does not prove code was written or tested.

### 2026-12-15 — аудитория, платформы, Dock и визуальная концепция / audience, platforms, Dock, and visual concept

- Владелец уточнил: Spog должна быть особенно проста для студентов и людей, которые не дружат с техникой и не хотят собирать отдельные программы для базовых задач. Это целевое направление владельца; спрос ещё нужно подтвердить.
- Цель платформ: начать с Mac; позже изучить Windows, Linux, Android, iOS и iPadOS. На телефонах/планшетах возможны отдельные короткие сценарии. Никакая дополнительная платформа пока не поддерживается. Минимальную macOS не назначать до проверки Swift/Xcode, Intel и Apple Silicon.
- Добавлен запрос проверить безопасный выбор стороны Dock (слева/снизу/справа). Агент сначала должен проверить документированный способ, последствия, отмену и совместимость, не делать скрытого перезапуска Dock.
- README обновлён: концепт Spog с абстрактным светом, «стеклянными» панелями и оригинальной лентой-S. Добавлена анимированная SVG-концепция, в которой рисуется S и появляются карточки простых инструментов. Это иллюстрация идеи, не экран приложения и не GIF; проверить отрисовку на GitHub. SVG учитывает Reduce Motion средствами браузера, но это не доказывает поведение будущего приложения.
- SECURITY.md добавлен как проектные требования, не аудит и не готовое заявление безопасности. В roadmap записаны простые базовые PDF/Office/фото/видео сценарии и долгий риск полного редакторского набора.
- Задача #1 обновлена: проверить доступ облачной среды и feasibility Dock-side setting, сделать узкий прототип только при документированном безопасном пути; иначе дать подтверждённый блокер и альтернативу. Следующие задачи — исследование студентов/начинающих пользователей и матрица платформ.
- Функциональность ещё не реализована. Никакая версия macOS/Windows/Linux/Android/iOS/iPadOS не подтверждена; GIF и реальные экраны приложения не добавлялись.

### 2026-12-15 — целевой образ Spog / intended product direction

Владелец сформулировал желание: одно приложение для базовых повседневных задач, чтобы студенту или новичку не приходилось устанавливать и осваивать множество инструментов. README и Product Brief теперь говорят об этом прямо, сохраняя различие между целью и подтверждённым спросом. Продвинутые PDF/Word/Excel/фото/видео редакторы и системные функции остаются кандидатами на дальнейшее исследование; они не входят автоматически в первую версию.

The owner wants one approachable app for basic everyday tasks so students and beginners do not need to install and learn many separate tools. README and Product Brief state this clearly while distinguishing the goal from validated demand. Advanced PDF/Word/Excel/photo/video editors and system features remain later candidates, not an automatic first-release scope.

### 2026-12-15 — убрана неудачная анимация из README / rough animation removed

После просмотра пользователь отметил, что S-лента выглядит неровно. Удалены ссылка на концептуальную SVG-анимацию из README и сам assets/spog-intro.svg. README оставляет только временную иконку и прямо говорит, что GIF с интерфейсом будет после появления проверенного прототипа. Реального UI и GIF сейчас нет.

After review, the owner said the ribbon animation looked crooked. Removed the SVG animation from the README and deleted assets/spog-intro.svg. README now keeps the temporary icon and says a real interface GIF should come after a validated prototype. There is no app UI or GIF yet.

### 2026-12-15 — приоритет студенческого семестрового планера / student planner priority

Владелец уточнил, что главное — понятный планер для студента: предметы в текущем семестре; экзамены, зачёты, курсовые и дедлайны; статус/важность; список того, что сделать сегодня и на этой неделе. README, PRODUCT_BRIEF, roadmap и TASKS обновлены. Это пока главная продуктовая гипотеза, не работающая функция и не подтверждённый спрос.

The owner clarified that the key idea is a simple student planner: current-semester courses; exams, tests, coursework, and deadlines; status/importance; and a clear today/this-week list. README, Product Brief, roadmap, and task queue were updated. This is a product hypothesis, not a working feature or validated demand.

Облачному агенту отправлено новое указание: переключить первый прототип с проверки стороны Dock на планер семестра. Dock остаётся backlog. Проверить фактический ответ агента до заявления, что он переключился.

### Уточнение: «Постановщик» — Stage Manager, не Dock / clarification

Пользователь прислал скрин настроек macOS Stage Manager и уточнил, что просит менять расположение ленты окон/приложений Stage Manager. Ранее это ошибочно записали как изменение позиции Dock; исправлено в README, Product Brief, roadmap, TASKS и issue-контексте. [Руководство Apple](https://support.apple.com/en-ie/guide/mac-help/mchl534ba392/27/mac/27) описывает ленту слева и не перечисляет отдельную настройку стороны. [Стороннее руководство Mac Field Guide](https://macfieldguide.com/spaces/stage-manager-not-working/) сообщает, что Stage Manager переходит вправо, если Dock поставить слева. Нужно проверить на устройстве; этот обход меняет и Dock. В TASKS это ограниченный follow-up после планера, с обязательным раскрытием побочного эффекта.

The user shared macOS Stage Manager settings and clarified they mean moving the Stage Manager app/window strip. The earlier Dock interpretation was wrong and has been corrected across README, Product Brief, roadmap, task queue, and task context. Apple's guide documents the strip on the left without a separate side control; a third-party Mac Field Guide says it shifts right when the Dock is placed on the left. Verify on device; that workaround also moves the Dock. The task remains a limited follow-up after the student planner with the side effect disclosed.

## Формат следующей записи / Next log entry format

Добавляй новую запись сверху с датой, задачей/ответственным агентом, точными изменёнными файлами, источниками, командами/результатами проверок, ограничениями, ссылкой на PR или точным блокером и следующим действием владельца. Не переписывай старые итоги как будто работа была сделана позже.

Add new entries at the top with date, task/agent, exact changed files, sources, commands and check results, limitations, PR link or precise blocker, and next owner action. Preserve older entries as historical facts.
