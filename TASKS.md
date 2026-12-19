# Очередь задач / Agent task queue

Владелец хочет простое приложение для студентов и людей, которым не хочется разбираться в технике: сначала Mac, затем — если проверка и ресурсы позволят — Windows, Linux, Android, iOS и iPadOS. Начинай с PROJECT_LOG.md, затем читай FEATURE_ROADMAP.md, SECURITY.md и AGENTS.md. Один запуск — один ограниченный результат. Не заявляй о реализованных функциях без кода и проверок.

The owner wants an approachable app for students and less technical users: Mac first, then possibly Windows, Linux, Android, iOS, and iPadOS if validated and feasible. Start with the project diary, roadmap, security plan, and agent rules. One bounded deliverable per run; never claim a feature exists without code and checks.

> **Инфраструктура 2026-12-17 / Infrastructure 2026-12-17:** локальный ежедневный запуск OpenCode настроен, ключи подключены через приватный env-файл, preflight пройден; полный цикл проверялся только во временной копии. Это не закрывает ни одну продуктовую задачу. Реальный цикл владелец запускает вручную через `scripts/opencode/run-daily.command`. / The local daily OpenCode runner is configured, provider keys are connected through a private env file, and preflight passed; a full cycle was tested only in a temporary copy. This does not close any product task. The owner starts the real cycle manually via `scripts/opencode/run-daily.command`.
>
> **Инфраструктура 2026-12-18 / Infrastructure 2026-12-18:** GigaChat-транспорт переведён на V2 hook `http.request`; исправлен неожидаемый Promise в `createErrorResponse` (ложный `provider.invalid-output`), после чего 429 останавливает провайдера без повтора, а одиночный вызов `GigaChat-2` вернул `OK`. Официальный `api.giga.chat` с этого Mac недоступен, поэтому в приватном env-файле временно задан старый хост Sber (`GIGACHAT_API_URL`) — только до 2026-12-24 включительно; после этой даты проверить официальный endpoint. Единственная загружаемая копия плагина — проектная; `steps` у `reviewer`/`notifier` исправлены (4/2) после `Maximum step limit reached`; проверки: 41 unit-тест, синтаксис, `--preflight` до реальных вызовов все семь `READY` без inference, после фактических ошибок Cohere/Gemini/Copilot/OpenRouter/GigaChat отмечены исчерпанными в ledger и `READY` только `opencode`/`cloudflare`. Неудачная задача помечается попробованной, цикл переходит к следующей (стоп после 3 подряд, `--max-failures`/`SPOG_MAX_TASK_FAILURES`); `SPOG_GIGACHAT_NOTICE_MODEL` позволяет обойти 404 `GigaChat-2-Lite` в stop-notice. Старые GitHub Actions workflow `Swift CI` и `macOS planner build` отключены, файл `.github/workflows/swift-ci.yml` удалён из ветки. Продакшн-цикл не запускался. / GigaChat transport now uses the scoped V2 `http.request` hook; the un-awaited `createErrorResponse` Promise (false `provider.invalid-output`) is fixed, so 429 stops without retry and one `GigaChat-2` call returned `OK`. Official `api.giga.chat` times out here; the private env file temporarily sets Sber's legacy host via `GIGACHAT_API_URL` only through 2026-12-24 inclusive; recheck afterwards. The project plugin is the sole loaded copy; `steps` on `reviewer`/`notifier` fixed (4/2) after `Maximum step limit reached`; 41 unit tests, syntax checks, and preflight initially all seven `READY` without inference; after actual Cohere/Gemini/Copilot/OpenRouter/GigaChat errors they are marked exhausted in the ledger and only `opencode`/`cloudflare` remain READY. Failed tasks are marked attempted and the cycle moves on (stop after 3 consecutive, `--max-failures`/`SPOG_MAX_TASK_FAILURES`); `SPOG_GIGACHAT_NOTICE_MODEL` can override the observed 404 `GigaChat-2-Lite` in stop-notice. Old GitHub Actions workflows `Swift CI` and `macOS planner build` are disabled and `.github/workflows/swift-ci.yml` is removed from the branch. Production loop not launched.
>
> **Инфраструктура 2026-12-19 / Infrastructure 2026-12-19:** `ensure_draft_pr` теперь повторяет временные сбои `gh pr list` до 3 попыток с задержкой 2 и 4 с; после исчерпания попыток ошибка фиксируется как сбой задачи. Добавлены тесты на повтор, исчерпание попыток и отсечение дубликата заголовка; 50 unit-тестов проходят, синтаксис и `git diff --check` чистые. Один ручной дневной запуск создал черновой PR #10 только с `docs/StageManagerStripInvestigation.md`; stop-notice отправлен через `gigachat/GigaChat-2-Lite`; все дневные провайдеры на 2026-12-19 отмечены исчерпанными, повторный продакшн-цикл не запускался. / `ensure_draft_pr` retries transient `gh pr list` failures up to 3 attempts with 2 s and 4 s delays; after all attempts fail the error is recorded as a failed task. Added tests for retry, exhausted attempts, and duplicate-title rejection; 50 unit tests pass and syntax/diff checks are clean. One manual daily run created draft PR #10 with only `docs/StageManagerStripInvestigation.md`; the stop notice was delivered via `gigachat/GigaChat-2-Lite`; all daily providers for 2026-12-19 are marked exhausted and the production loop was not rerun.

## 1. Первый сценарий: планер учебного семестра / First workflow: student semester planner

**Статус / Status: Open — первая задача облачных агентов / first cloud-agent task**

Проверь, что облачная среда может читать и писать именно Koika19/spog-mac. Сначала исследуй актуальные студенческие планеры и реальные отзывы студентов о том, как они ведут предметы, экзамены, зачёты и дедлайны; укажи источники, дату и ограничения. Не выдумывай интервью и не связывайся с пользователями от имени владельца. Сверь доступную сборку Swift/macOS, Intel и Apple Silicon, старые версии ОС и предложи обоснованный минимум macOS.

Если среда может собрать и проверить приложение, подготовь минимальный оригинальный прототип одной понятной функции планера: текущий семестр с предметами, отдельными экзаменами/зачётами/курсовыми, сроком и статусом, плюс короткий список важного на сегодня/неделю. Держи добавление простым для новичка, работай локально и не добавляй фоновых служб/сетевых запросов. Не делай полный календарь, редакторы, другие платформы или весь набор функций. Если сборка/доступ невозможны — запиши точный блокер. Попроси независимое ревью; черновой PR открывай только при подтверждённой записи и прохождении проверок. Не мержить. Обнови TASKS.md и PROJECT_LOG.md фактическими результатами.

Research current student planners and real student feedback about courses, exams, tests, and deadlines. Include source, date, and limits. Do not invent interviews or contact users on the owner's behalf. Check available Swift/macOS build, Intel/Apple Silicon, older OS, and recommend a justified minimum macOS.

If the environment can build and validate the app, make a minimal original prototype of one clear planner feature: current semester with courses, separate exams/tests/coursework, deadlines and status, plus a short today/this-week priority list. Keep adding items simple for novices; local-first, no background services or network requests. Do not build a full calendar, editors, other platforms, or all modules. Record the exact blocker if access/build is unavailable. Request independent review; open a draft PR only after verified write access and checks; never merge. Update TASKS.md and PROJECT_LOG.md with observed results.

**Готово, когда / Done when:** один сценарий проверен; показан реальный build/test результат или точный блокер, независимое ревью, список неподтверждённых систем; PR черновой при успехе.

## 2. Проверить сторону ленты Stage Manager / Investigate Stage Manager strip side

**Статус / Status: Backlog**

Владелец имеет в виду именно ленту недавних приложений Stage Manager, которая по умолчанию появляется слева. Исследовать официальный список настроек и проверить на Mac, можно ли переместить ленту вправо. Учесть сообщение актуального стороннего источника о связи с расположением Dock: если перенести Dock влево, лента Stage Manager оказывается справа. Не выдавать это за независимую настройку Stage Manager. Если это единственный путь, явно показать побочный эффект и предложить обратимое действие; никаких скрытых изменений системных настроек. Сначала feasibility и предложение владельцу, не кодить до подтверждения trade-off.

## 3. Матрица платформ / Platform support matrix

Для Mac проверить реальную сборку, минимальную macOS, Xcode/Swift, Intel и Apple Silicon. Позже отдельно исследовать Windows, Linux, Android, iOS и iPadOS; телефонные сценарии адаптировать к небольшому экрану. Не обещать поддержку без реального build/test.

## 4. Исследование аудитории / Audience research

Сравнить студентов и менее технических пользователей; наборы «всё-в-одном» и отдельные приложения; запросы о простоте настройки. Изучать разные возраста, женщин и доступность, не обобщая единичные сигналы. Не связываться с людьми от имени владельца.

## Дальше / Later

- Локализация RU/EN, затем остальные языки волнами с проверкой носителями.
- Таймер и перерывы, звуки, заметки и цитаты.
- Фото/видео/PDF/Office — сначала ограниченные операции и проверка безопасности/лицензий; полноценные редакторы отдельно.
- Остальные платформы — после проверки Mac-сценария и переносимости.
- Полный порядок функций и критерии: FEATURE_ROADMAP.md.
