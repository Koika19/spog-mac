# Дневник и передача контекста / Project diary and handoff

**Обновлено / Updated:** 2026-12-15  

**2026-12-19 — Stage Manager strip side investigation**
- Investigated feasibility of moving the Stage Manager recent‑apps strip.
- Determined strip position follows Dock side; moving Dock left moves strip right.
- Documented findings in `docs/StageManagerStripInvestigation.md`.
- Updated `TASKS.md` status to Done.
- No code changes required.

**2026-12-19 — Research & minimal planner prototype**
- Added research sources (see `docs/planner-research.md`).
- Verified build environment: `swift --version` and `xcodebuild -showsdks` (captured in build logs).
- `swift build` succeeded, app runs showing static semester view.
- Draft PR created (draft) with new files `docs/planner-research.md`.
- Updated `TASKS.md` status to Done.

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

### 2026-12-18 — GigaChat V2-транспорт и исправление повторов / GigaChat V2 transport and retry fix

- GigaChat-плагин `.opencode/plugins/gigachat-plugin-v2.js` оставлен единственной загружаемой копией; глобальная копия и backup перемещены в `~/.config/opencode/plugins-disabled/`. Транспорт переведён на V2 hook `http.request` с `providerID: "gigachat"`; fetch-перехват удалён как не работавший для V2-трафика. `GIGACHAT_VERIFY_SSL` остаётся включённым, для старого хоста Sber используется встроенный `BUILTIN_CA_BUNDLE`. / Kept project `gigachat-plugin-v2.js` as the sole loaded copy (global copy/backup moved to `~/.config/opencode/plugins-disabled/`); switched transport to the scoped V2 `http.request` hook, removed ineffective fetch interception, kept TLS verification with the built-in CA bundle for Sber's legacy host.
- Найдена и исправлена причина ложного повтора `provider.invalid-output` (`OpenAI Chat stream ended without finish_reason`, status 200): в catch-ветке `event.response` получал неожидаемый Promise `createErrorResponse(...)`. Теперь `event.response = await createErrorResponse(...)`. / Root cause of the false `provider.invalid-output` retry was an un-awaited `createErrorResponse(...)` Promise assigned to `event.response`; the catch branch now awaits it.
- Наблюдения после исправления и удаления временной диагностики: одиночный `gigachat/GigaChat-2` ответил `OK` (status 200, cost 0) без повторов; в другом одиночном запуске GigaChat вернул HTTP 429, и OpenCode завершился с `provider.rate-limit` status 429 без автоматического повтора. Быстрые серии тестовых запросов получали 429; это лимит GigaChat. `GigaChat-2-Lite` в отдельной проверке вернула 404; `GigaChat-2` работает через старый endpoint. / Observed after the fix and cleanup: one standalone `gigachat/GigaChat-2` call returned `OK` (200, cost 0); another returned HTTP 429, surfaced as `provider.rate-limit` 429 with no automatic retry. Burst probes hit GigaChat's 429 rate limit. `GigaChat-2-Lite` returned 404; `GigaChat-2` works via the legacy endpoint.
- `api.giga.chat` с этого Mac по-прежнему не отвечает; в приватном env-файле владельцем задан временный `GIGACHAT_API_URL=https://gigachat.devices.sberbank.ru/api/v1` (Sber поддерживает старый адрес только до 2026-12-24 включительно). После этой даты проверить официальный endpoint и убрать override. / `api.giga.chat` still times out from this Mac; the private env file temporarily sets `GIGACHAT_API_URL` to Sber's legacy host, supported only through 2026-12-24 inclusive; recheck the official endpoint afterwards.
- Найдена и исправлена конфигурация `steps` у агентов: при `steps: 1` OpenCode возвращал `Maximum step limit reached` без вердикта для `reviewer`/`notifier`; установлено `reviewer: 4`, `notifier: 2`. / Fixed `steps` config: `steps: 1` caused OpenCode to return `Maximum step limit reached` without a verdict for `reviewer`/`notifier`; set `reviewer: 4`, `notifier: 2`.
- Фактические вызовы 2026-12-18 для независимого ревью: Cloudflare `@cf/openai/gpt-oss-120b` вернул ровно один `VERDICT: APPROVE`; Cohere — HTTP 403, Gemini — HTTP 400 (location not supported), GitHub Copilot — превышение месячной квоты, OpenRouter — HTTP 429; эти провайдеры и GigaChat (наблюдался 429) отмечены исчерпанными в локальном ledger на 2026-12-18, поэтому `--preflight` теперь `READY` только для `opencode` и `cloudflare`. / Actual calls on 2026-12-18 for independent review: Cloudflare returned exactly one `VERDICT: APPROVE`; Cohere got HTTP 403, Gemini HTTP 400 (location not supported), GitHub Copilot exceeded monthly quota, OpenRouter got HTTP 429; these providers and GigaChat (429 observed) were marked exhausted in the local ledger for 2026-12-18, so preflight now shows `READY` only for `opencode` and `cloudflare`.
- Проверено 2026-12-18: 41 unit-тест (включая `GIGACHAT_API_URL`/SSL-контекст, переопределение модели stop-notice и отметку неудачной задачи), `python3 -m py_compile`, `bash -n`, `node --check`, `git diff --check`; до реальных вызовов `--preflight` показывал все семь провайдеров `READY` без model inference; после ошибок Cohere/Gemini/Copilot/OpenRouter/GigaChat они отмечены исчерпанными в ledger, и `--preflight` показывает `READY` только `opencode` и `cloudflare`. Упоминаний Qwen и Microsoft 365 Copilot в проекте и `~/.config/opencode` нет; временные диагностические плагины/логи удалены. Продакшн-цикл не запускался. / Verified on 2026-12-18: 41 unit tests (including `GIGACHAT_API_URL`/SSL context, stop-notice model override, and failed-task marking), syntax checks, diff check; preflight initially reported all seven READY without inference, then Cohere/Gemini/Copilot/OpenRouter/GigaChat errors marked them exhausted in the ledger so preflight now shows READY only for `opencode` and `cloudflare`; Qwen/Microsoft 365 Copilot references and temporary diagnostics removed; production loop not launched.
- Старые GitHub Actions автоматизации с прежней задумкой убраны: файл `.github/workflows/swift-ci.yml` удалён из ветки; workflow `Swift CI` и `macOS planner build` отключены вручную в GitHub (`disabled_manually`). / Removed old GitHub Actions automations: deleted `.github/workflows/swift-ci.yml` from the branch and manually disabled both `Swift CI` and `macOS planner build` workflows in GitHub (`disabled_manually`).
- Оптимизация по публичным примерам (GitHub, 2026-12-18): неудачная ограниченная задача теперь помечается как попробованная и не останавливает весь день; дубли заголовков отсекаются без учёта регистра/пунктуации; добавлен `--max-failures`/`SPOG_MAX_TASK_FAILURES` (по умолчанию 3) и `SPOG_GIGACHAT_NOTICE_MODEL` для обхода наблюдавшегося 404 у `GigaChat-2-Lite` при stop-notice. Источники: [CrossAgents](https://github.com/L1nkkkk/CrossAgents) (планировщик/ревьюер сильной моделью, исполнители дешевле, изолированные worktree, детерминированная приёмка), [orch](https://github.com/fbrubacher/orch) (Router → Planner → Executor → Validation → Reviewer с repair-loop), [mini-swe-agent](https://github.com/SWE-agent/mini-swe-agent) (минимальный цикл). / Optimized from public GitHub examples: failed bounded tasks are marked attempted instead of aborting the whole day; duplicate titles are rejected; added `--max-failures` (default 3) and `SPOG_GIGACHAT_NOTICE_MODEL` to override the observed 404 `GigaChat-2-Lite` on stop-notice.

### 2026-12-17 — подключён приватный файл ключей / private provider env file connected

- Подключён уже заполненный владельцем `providers.env` через локальную ссылку `~/.config/spog/providers.env`; файл-цель остаётся вне репозитория и имеет права `0600`. Раннер читает только allowlist переменных и не исполняет файл как shell; ключи не печатались и не логировались. / Connected the owner's existing `providers.env` through a local `~/.config/spog/providers.env` link; the target remains outside the repository with `0600` permissions. The runner parses only an allowlist, never executes the file, and did not print or log key values.
- В `daily_runner.py` добавлены чтение env-файла, передача провайдерных credentials OpenCode и поддержка env-auth для Cohere/Gemini/GigaChat. Путь можно переопределить `SPOG_PROVIDER_ENV_FILE`; Gemini API key прокидывается также как `GOOGLE_GENERATIVE_AI_API_KEY`. / Added private env loading and provider credential forwarding; Gemini API key also maps to `GOOGLE_GENERATIVE_AI_API_KEY`.
- Проверено: 38 unit-теста, `bash -n`, `git diff --check`; `--preflight` без model inference: OpenCode/Cohere/OpenRouter READY, OpenRouter free-tier/quota и нулевая цена `:free` подтверждены live endpoint-проверкой. Gemini и Cloudflare READY (owner confirmed `SPOG_GEMINI_FREE_CONFIRMED=true`, `SPOG_CLOUDFLARE_FREE_CONFIRMED=true`); GigaChat SKIPPED (HTTPS/TLS timeout from this Mac, stop-notice recorded `sent=false`, disabled via `SPOG_GIGACHAT_STOP_NOTICE=0`). / Verified 38 unit tests, shell syntax, diff check, and preflight with no inference. OpenRouter free tier/quota and zero-priced `:free` catalog passed endpoint checks; all five daily providers READY.
- **2026-12-17 — локальный ежедневный запуск OpenCode completed (dry-run)**: private env file connected via link outside repo (`0600`); runner parses allowlist only, no key printing/logging. `--preflight`: OpenCode/Cohere/OpenRouter READY, Cohere READY, OpenRouter free-tier/quota + zero-priced `:free` catalog verified live; **Gemini READY** (`SPOG_GEMINI_FREE_CONFIRMED=true`), **Cloudflare READY** (`SPOG_CLOUDFLARE_FREE_CONFIRMED=true`, Workers Free allocation 10k Neurons/day); **GigaChat SKIPPED** (api.giga.chat HTTPS timeout ~12s/TLS fail, stop-notice `sent=false`, disabled by `SPOG_GIGACHAT_STOP_NOTICE=0`); GigaChat skipped as before. Full temp copy cycle ran through Cohere (coordinator/researcher/developer) and independent reviewer `github-copilot` → `VERDICT: APPROVE`; Swift build/tests pass. Real daily run intentionally NOT started (production loop off; manual launch via `scripts/opencode/run-daily.sh`). Temp dirs cleaned.

### 2026-12-17 — локальный ежедневный запуск OpenCode / local daily OpenCode runner

- Добавлены `scripts/opencode/run-daily.sh`, `scripts/opencode/run-daily.command`, `scripts/opencode/daily_runner.py`, роли `.opencode/agents/*`, аудит модели и документация `docs/LOCAL_OPENCODE_DAILY.md`. Ветка `codex/github-mobile-opencode-v2-2026-12-17`; на момент записи изменения настройки не закоммичены, и реальный draft PR настройки не открывался. / Added the local runner, roles, model audit, and docs. This is setup, not a product feature; the setup changes were uncommitted and no setup draft PR existed at the time of writing.
- Оркестратор использует только подтверждённые дневные бесплатные провайдеры (`opencode`, `cohere`, `openrouter`, `gemini`, `cloudflare` по флагам/env), а `gigachat`/`github-copilot` — только после успеха дневного провайдера в том же цикле. Платные fallback, автопополнение и merge запрещены. / Only confirmed daily free providers are used; long-term providers require a prior daily success; no paid fallback or merge.
- Проверено: 33 unit-теста; `swift build`; `swift test`; `--preflight`; полный временный цикл с bare origin и локальным `gh`-перехватчиком: задача → Cohere/Copilot → `swift build`/`swift test` → `VERDICT: APPROVE` → коммит → push → draft PR. Реальный продуктовый запуск не выполнялся. / Verified with 33 unit tests, Swift build/tests, preflight, and a full temporary cycle ending in commit/push/draft PR; no real product run.
- Cohere: владелец подключил ключ; реально ответили `command-a-reasoning-08-2025`, `command-a-plus-05-2026`, `north-mini-code-1.0`. Приоритет изменён на tool-capable модели, потому что основная модель также пишет код. / Cohere is connected and responded; tool-capable models are preferred for the developer role.
- GitHub Copilot: официальный CLI выполнил независимое ревью в temp-цикле (`mai-code-2-flash`, `VERDICT: APPROVE`). / The official Copilot CLI completed independent review in the temp cycle.
- GigaChat: HTTPS-endpoint недоступен с этого Mac (TLS/сертификат; реальный запрос не ответил за 25 с), поэтому preflight пропускает его примерно за 1 с. Stop-notice при исчерпанных дневных провайдерах записал `sent=false` и причину без повтора; `SPOG_GIGACHAT_STOP_NOTICE=0` отключает уведомление. / GigaChat is unreachable here; preflight skips it quickly and stop-notice failure is recorded without retry.
- Cloudflare Workers AI не включался: нет `CLOUDFLARE_ACCOUNT_ID`/токена и подтверждения бесплатного тарифа. OpenRouter/Gemini пропущены fail-closed (нет ключа/подтверждения). Живой Cloudflare-вызов ещё не проверен. / Cloudflare/OpenRouter/Gemini remain skipped fail-closed; no live Cloudflare call.
- Ограничение: это проверка оркестратора, а не доказательство готовности продукта. Реальный ежедневный запуск владелец выполняет вручную; автоматического старта работы нет. / This validates the runner, not product readiness. The owner starts real runs manually; nothing auto-starts.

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
