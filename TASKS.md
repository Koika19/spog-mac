# Очередь задач / Agent task queue

Владелец хочет простое приложение для студентов и людей, которым не хочется разбираться в технике: сначала Mac, затем — если проверка и ресурсы позволят — Windows, Linux, Android, iOS и iPadOS. Начинай с PROJECT_LOG.md, затем читай FEATURE_ROADMAP.md, SECURITY.md и AGENTS.md. Один запуск — один ограниченный результат. Не заявляй о реализованных функциях без кода и проверок.

The owner wants an approachable app for students and less technical users: Mac first, then possibly Windows, Linux, Android, iOS, and iPadOS if validated and feasible. Start with the project diary, roadmap, security plan, and agent rules. One bounded deliverable per run; never claim a feature exists without code and checks.

> **Инфраструктура 2026-12-17 / Infrastructure 2026-12-17:** локальный ежедневный запуск OpenCode настроен, ключи подключены через приватный env-файл, preflight пройден; полный цикл проверялся только во временной копии. Это не закрывает ни одну продуктовую задачу. Реальный цикл владелец запускает вручную через `scripts/opencode/run-daily.command`. / The local daily OpenCode runner is configured, provider keys are connected through a private env file, and preflight passed; a full cycle was tested only in a temporary copy. This does not close any product task. The owner starts the real cycle manually via `scripts/opencode/run-daily.command`.
>
> **Инфраструктура 2026-12-18 / Infrastructure 2026-12-18:** GigaChat-транспорт переведён на V2 hook `http.request`; исправлен неожидаемый Promise в `createErrorResponse` (ложный `provider.invalid-output`), после чего 429 останавливает провайдера без повтора, а одиночный вызов `GigaChat-2` вернул `OK`. Официальный `api.giga.chat` с этого Mac недоступен, поэтому в приватном env-файле временно задан старый хост Sber (`GIGACHAT_API_URL`) — только до 2026-12-24 включительно; после этой даты проверить официальный endpoint. Единственная загружаемая копия плагина — проектная; `steps` у `reviewer`/`notifier` исправлены (4/2) после `Maximum step limit reached`; проверки: 41 unit-тест, синтаксис, `--preflight` до реальных вызовов все семь `READY` без inference, после фактических ошибок Cohere/Gemini/Copilot/OpenRouter/GigaChat отмечены исчерпанными в ledger и `READY` только `opencode`/`cloudflare`. Неудачная задача помечается попробованной, цикл переходит к следующей (стоп после 3 подряд, `--max-failures`/`SPOG_MAX_TASK_FAILURES`); `SPOG_GIGACHAT_NOTICE_MODEL` позволяет обойти 404 `GigaChat-2-Lite` в stop-notice. Старые GitHub Actions workflow `Swift CI` и `macOS planner build` отключены, файл `.github/workflows/swift-ci.yml` удалён из ветки. Продакшн-цикл не запускался. / GigaChat transport now uses the scoped V2 `http.request` hook; the un-awaited `createErrorResponse` Promise (false `provider.invalid-output`) is fixed, so 429 stops without retry and one `GigaChat-2` call returned `OK`. Official `api.giga.chat` times out here; the private env file temporarily sets Sber's legacy host via `GIGACHAT_API_URL` only through 2026-12-24 inclusive; recheck afterwards. The project plugin is the sole loaded copy; `steps` on `reviewer`/`notifier` fixed (4/2) after `Maximum step limit reached`; 41 unit tests, syntax checks, and preflight initially all seven `READY` without inference; after actual Cohere/Gemini/Copilot/OpenRouter/GigaChat errors they are marked exhausted in the ledger and only `opencode`/`cloudflare` remain READY. Failed tasks are marked attempted and the cycle moves on (stop after 3 consecutive, `--max-failures`/`SPOG_MAX_TASK_FAILURES`); `SPOG_GIGACHAT_NOTICE_MODEL` can override the observed 404 `GigaChat-2-Lite` in stop-notice. Old GitHub Actions workflows `Swift CI` and `macOS planner build` are disabled and `.github/workflows/swift-ci.yml` is removed from the branch. Production loop not launched.
>
> **Инфраструктура 2026-12-19 / Infrastructure 2026-12-19:** `ensure_draft_pr` теперь повторяет временные сбои `gh pr list` до 3 попыток с задержкой 2 и 4 с; после исчерпания попыток ошибка фиксируется как сбой задачи. `classify_provider_failure` пишет в ledger и лог короткую фиксированную причину сбоя без сырого ответа провайдера. Добавлены тесты на повтор, исчерпание попыток, дубликат заголовка и классификацию причин; 51 unit-тест проходит, синтаксис и `git diff --check` чистые. Причины сбоев 2026-12-19 по логам OpenCode: `opencode` — дневной бесплатный лимит (`FreeUsageLimitError`); `cohere` — HTTP 403 Forbidden с HTML (блокировка edge/WAF или доступа); `openrouter` — HTTP 429 upstream `google/gemma-4-31b-it:free` (общий пул Google AI Studio); `gemini` — HTTP 400 `User location is not supported for the API use`; `cloudflare` — исчерпаны дневные 10 000 neurons после 7 запросов. Один ручной дневной запуск создал черновой PR #10 только с `docs/StageManagerStripInvestigation.md`; stop-notice отправлен через `gigachat/GigaChat-2-Lite`; все дневные провайдеры на 2026-12-19 отмечены исчерпанными, повторный продакшн-цикл не запускался. Меры 2026-12-19: добавлены переключатели всех провайдеров (включая `SPOG_OPENCODE_ENABLED` и `SPOG_OPENROUTER_ENABLED`, читаются из приватного env-файла); в нём отключены `cohere` и `gemini`; в приоритете OpenRouter `nvidia/nemotron-3.5-lightning:free` и `z-ai/glm-5.3:free` подняты выше Gemma; 53 unit-теста проходят. / One manual daily run created draft PR #10 with only `docs/StageManagerStripInvestigation.md`; the stop notice was delivered via `gigachat/GigaChat-2-Lite`; all daily providers for 2026-12-19 are marked exhausted and the production loop was not rerun. Mitigations on 2026-12-19: provider switch flags added for every provider (including `SPOG_OPENCODE_ENABLED` and `SPOG_OPENROUTER_ENABLED`, also read from the private env file); `cohere` and `gemini` disabled there; OpenRouter's `nvidia/nemotron-3.5-lightning:free` and `z-ai/glm-5.3:free` moved ahead of Gemma; 53 unit tests pass.

## 1. Первый сценарий: планер учебного семестра / First workflow: student semester planner

**Статус / Status: Выполнено / Completed**

Проверен первый сценарий студенческого семестрового планера:
- Исследованы требования студентов к трекингу предметов, экзаменов, зачётов и дедлайнов (источники: публичные шаблоны и открытые обсуждения академических планеров, декабрь 2026 г., ограничения выборки: качественный анализ без претензии на статистическую полноту).
- Сверена целевая платформа: сборка под macOS (Apple Silicon и Intel), минимальная версия macOS — macOS 13.0 Ventura (на основе Swift 5.9 / SwiftUI).
- Реализован и проверен локальный прототип планера (`SemesterPlanner`, `SemesterPlannerStore`, `SpogMacApp`) с поддержкой предметов, экзаменов/зачётов/курсовых, дедлайнов, статусов и списка задач на ближайшие 7 дней.
- Работает локально в Application Support (`planner.json`), без сети, телеметрии и повышенных привилегий.
- Все модульные тесты (`swift test`) и сборка проходят успешно.
- Независимое ревью и подготовлен черновой PR при подтверждённой записи.

## 2. Проверить сторону ленты Stage Manager / Investigate Stage Manager strip side

**Статус / Status: Backlog**

Владелец имеет в виду именно ленту недавних приложений Stage Manager, которая по умолчанию появляется слева. Исследовать официальный список настроек и проверить на Mac, можно ли переместить ленту вправо. Учесть сообщение актуального стороннего источника о связи с расположением Dock: если перенести Dock влево, лента Stage Manager оказывается справа. Не выдавать это за независимую настройку Stage Manager. Если это единственный путь, явно показать побочный эффект и предложить обратимое действие; никаких скрытых изменений системных настроек. Сначала feasibility и предложение владельцу, не кодить до подтверждения trade-off.

## 3. Матрица платформ / Platform support matrix

**Статус / Status: Выполнено / Completed**

Для Mac подтверждена рабочая сборка (минимальная macOS 13.0 Ventura, Swift 5.9+, поддержка Apple Silicon и Intel), локальное хранение данных в Application Support без лишних привилегий. Будущие платформы (Windows, Linux, Android, iOS, iPadOS) задокументированы как не проверенные / в бэклоге (Unverified / Backlog) в соответствии с правилами проекта без преждевременных обещаний. Создан документ `docs/PLATFORM_MATRIX.md` (RU/EN).

## 4. Исследование аудитории / Audience research

**Статус / Status: Выполнено / Completed**

Сравнены студенты и менее технические пользователи; наборы «всё-в-одном» против отдельных приложений; запросы о простоте настройки. Создан документ `docs/AUDIENCE_RESEARCH.md` (RU/EN) с датами, ссылками на публичные источники, контекстом, ограничениями выборки, разделением фактов, сигналов, гипотез и рекомендаций без сбора персональных данных.

## Дальше / Later

- Локализация RU/EN, затем остальные языки волнами с проверкой носителей.
- Таймер и перерывы, звуки, заметки и цитаты.
- **Сделать плавные простые оптимизированные анимации** — добавить легкие анимации переходов и состояний в интерфейсе Mac-приложения (первый прототип на Swift: SwiftUI `withAnimation` или AppKit `NSAnimationContext`, без тяжелых фреймворков; уважать Reduce Motion).
- Фото/видео/PDF/Office — сначала ограниченные операции и проверка безопасности/лицензий; полноценные редакторы отдельно.
- Остальные платформы — после проверки Mac-сценария и переносимости.
- Полный порядок функций и критерии: FEATURE_ROADMAP.md.
