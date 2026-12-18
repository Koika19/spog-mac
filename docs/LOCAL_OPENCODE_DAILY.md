# Локальный ежедневный запуск OpenCode / Local daily OpenCode runner

## Русский

### Что это

Один локальный запуск на Mac для ежедневной работы над ограниченными задачами Spog Mac. Владелец вручную запускает оркестратор, а тот сам ведёт цикл задач, расходует дневные бесплатные лимиты подтверждённых провайдеров, проверяет изменения, коммитит, пушит ветку и открывает/обновляет **черновой PR**. PR никогда не мержится автоматически.

```bash
./scripts/opencode/run-daily.sh --preflight
./scripts/opencode/run-daily.sh
./scripts/opencode/run-daily.sh --model opencode/deepseek-v4.1-flash-free
./scripts/opencode/run-daily.sh --task "Одна ограниченная задача владельца"
```

На Mac для запуска «одной кнопкой» можно дважды щёлкнуть `scripts/opencode/run-daily.command` в Finder: он запускает Terminal с `caffeinate` и тем же ежедневным циклом (до 50 задач или 720 минут как предохранитель, пока не кончатся дневные бесплатные лимиты или открытые задачи). Повторный запуск в тот же день безопасен: ledger уже помечает исчерпанных провайдеров и не повторяет их.

Флаги: `--preflight` (только проверка провайдеров, без запросов к моделям), `--model provider/model` (предпочтительная основная дневная модель, по умолчанию `opencode/deepseek-v4.1-flash-free`), `--task` (явная одна задача), `--max-tasks` (по умолчанию 50), `--max-minutes` (по умолчанию 720), `--base` (базовая ветка для draft PR, по умолчанию `main`).

### Файл ключей провайдеров

Раннер автоматически читает `~/.config/spog/providers.env` при каждом запуске. Другой путь можно задать через `SPOG_PROVIDER_ENV_FILE`. Файл должен принадлежать текущему пользователю и иметь права `0600` (без доступа группы/остальных); он не исполняется как shell-код. Поддерживаются только переменные провайдеров, ключи не печатаются, не логируются и не копируются в репозиторий. Уже заданные переменные процесса имеют приоритет над файлом. Формат — `NAME='value'`, по одной записи на строку.

В файле используются `OPENROUTER_API_KEY`, `COHERE_API_KEY`, `GEMINI_API_KEY`, `CLOUDFLARE_ACCOUNT_ID`, `CLOUDFLARE_API_TOKEN`, `GIGACHAT_CREDENTIALS` и при необходимости временный `GIGACHAT_API_URL`. Gemini-ключ передаётся OpenCode также как `GOOGLE_GENERATIVE_AI_API_KEY`; Cloudflare-токен распознаётся раннером как `CLOUDFLARE_API_TOKEN`; GigaChat credentials передаются плагину. Это подключает секреты, но не подтверждает бесплатный тариф: Gemini требует отдельно `SPOG_GEMINI_FREE_CONFIRMED=true`, а Cloudflare — `SPOG_CLOUDFLARE_FREE_CONFIRMED=true` после проверки тарифа и возможного биллинга. Не ставьте подтверждение, если не проверили условия.

### Провайдеры и квоты

- **Дневные бесплатные провайдеры** (`opencode`, `cohere`, `openrouter`, `gemini`, `cloudflare`) — основной источник работы.
  - `opencode`: только модели, перечисленные локальным `opencode --standalone models` с суффиксом `-free`; при 401/402/403/429/лимите/квоте провайдер помечается исчерпанным до следующего дня.
  - `cohere`: учётные данные Cohere берутся из локального OpenCode auth или приватного env-файла; trial key подтверждён владельцем. Доступны модели из `opencode --standalone models`; приоритет сначала у моделей с проверенным вызовом инструментов, потому что основная дневная модель также выполняет роль `developer`: `cohere/command-a-reasoning-08-2025`, `cohere/north-mini-code-1.0`, `cohere/north-mini-code-1-0`, затем `cohere/command-a-plus-05-2026` и остальные. `command-a-plus` хорошо работает в ролях без инструментов, но при достижении лимита шагов в роли с инструментами Cohere может отклонить `tool_choice`, поэтому по умолчанию он не первый. Локальный дневной предохранитель — `SPOG_COHERE_DAILY_REQUESTS` (по умолчанию 40 запросов); при 401/402/403/429/квоте/биллинге/ошибке запроса провайдер помечается исчерпанным до следующего дня. Отключается `SPOG_COHERE_ENABLED=0`.
  - `openrouter`: fail-closed live-проверка `https://openrouter.ai/api/v1/key` и `/api/v1/models` перед каждым вызовом. Нужны `OPENROUTER_API_KEY` в окружении, `is_free_tier=true`, остаток дневной бесплатной квоты > 0, модель `:free` с нулевой ценой prompt/completion, текстом и tools. При 403/429/сети/неопределённой цене провайдер пропускается до следующего дня.
  - `gemini`: только при явном подтверждении владельца `SPOG_GEMINI_FREE_CONFIRMED=true`, сохранённом ключе и проекте Google AI Studio на Free tier без привязанного Cloud Billing; одной API key недостаточно, чтобы определить тариф. Проверить выбранную модель и проект в [Gemini API pricing](https://ai.google.dev/gemini-api/docs/pricing) и [AI Studio rate limits](https://aistudio.google.com/rate-limit). Локальный дневной лимит запросов `SPOG_GEMINI_DAILY_REQUESTS` (по умолчанию 50); остановка при ошибке квоты.
  - `cloudflare` (Cloudflare Workers AI, **не** AI Gateway): только при подтверждении владельца `SPOG_CLOUDFLARE_FREE_CONFIRMED=true`, наличии `CLOUDFLARE_ACCOUNT_ID` и одного из токенов `CLOUDFLARE_API_KEY` / `CLOUDFLARE_WORKERS_AI_TOKEN` / `CLOUDFLARE_API_TOKEN` в окружении (задавать вне репозитория), а также моделей `cloudflare-workers-ai/...` в выводе `opencode --standalone models`. Приоритет моделей: `@cf/openai/gpt-oss-120b`, `@cf/openai/gpt-oss-20b`, `@cf/meta/llama-4-scout-17b-16e-instruct`, затем остальные модели, не требующие платного billing. По официальной таблице Cloudflare некоторые модели требуют платёжный метод даже при наличии дневной квоты; раннер исключает их (`kimi-k2.6/k2.7-code`, `glm-5.2/5.3/5.3-flash`, перечисленные DeepSeek V4 и Inkling 2 Small). Локальный лимит — `SPOG_CLOUDFLARE_DAILY_REQUESTS` (по умолчанию 40 запросов); при 401/402/403/429/квоте/биллинге провайдер останавливается до следующего дня. Workers Free даёт 10 000 Neurons/день, после чего запросы прекращаются; на Workers Paid превышение тарифицируется. До включения владелец должен проверить именно свой тариф. AI Gateway не включается. Отключается `SPOG_CLOUDFLARE_ENABLED=0`.
- **Долгосрочные провайдеры** (`gigachat`, `github-copilot`) вызываются только в том же цикле, где уже был успешный ответ дневного провайдера. Они никогда не работают в одиночку: если дневные провайдеры исчерпаны или недоступны, цикл задач останавливается.
- Платные fallback, автопополнение, покупка кредитов и изменение тарифа запрещены. Единственное разрешённое владельцем исключение — уведомление об остановке (ниже).

### Уведомление об остановке через GigaChat

Когда дневные бесплатные лимиты закончились после реальной работы (провайдеры использовались и стали недоступны), разрешено **одно фиксированное уведомление об остановке** через самую дешёвую доступную модель GigaChat из списка (приоритет: `gigachat/GigaChat-2-Lite`, затем `GigaChat`, `GigaChat-2`, ...).

- Текст фиксированный, на русском и английском: работа остановлена, дневные лимиты бесплатных моделей исчерпаны или недоступны; продолжения задач нет.
- В запрос не попадают файлы репозитория, задачи, диффы или секреты; у агента `notifier` нет прав на инструменты; повторов и fallback нет.
- Отправляется не более одного раза в день; если GigaChat недоступен или запрос не прошёл, уведомление не повторяется. Перед вызовом выполняется быстрая HTTPS-проверка без ключей и промптов; при недоступном endpoint провайдер пропускается, а причина `sent=false` записывается в ledger/summary.
- Оркестратор не выбирает тариф, не оплачивает и не пополняет GigaChat. Бесплатный/платный тариф и доступ к нему владелец настраивает в своём аккаунте GigaChat; «самый дешёвый план» подразумевает активный минимальный платный доступ в аккаунте. Отключить уведомление: `SPOG_GIGACHAT_STOP_NOTICE=0`. Плагин использует `GIGACHAT_API_URL` (по умолчанию `https://api.giga.chat/v1`); на этом Mac официальный хост не отвечает, поэтому в приватном env-файле временно задан старый хост Sber `https://gigachat.devices.sberbank.ru/api/v1`, поддерживаемый, по документации Sber, только до 2026-12-24 включительно. После этой даты нужно проверить официальный endpoint и убрать временный override.
- Текст уведомления и факт отправки всегда записываются в локальный `summary-<дата>.md` и `runner.log`.

### Роли и проверки

1. `coordinator` выбирает одну ограниченную задачу из приложенного контекста (`TASKS.md`, запрос владельца, правила, уже сделанное) и не вызывает инструменты; иначе отвечает `NO_TASK`.
2. `researcher` готовит короткое резюме только по приложенному контексту, без инструментов и без выдуманных источников; при возможности используется другой дневной провайдер/модель.
3. `developer` реализует задачу только файловыми инструментами (до 16 шагов); shell/сеть/MCP/субагенты запрещены. Провайдер модели выбирает код оркестратора, а не модель.
4. Локальные проверки без API-секретов: `swift build` и `swift test` в изолированном worktree. Ошибки отправляются разработчику на исправление (не более двух попыток).
5. `reviewer` — независимая модель **другого** провайдера и модели, только чтение. PR возможен только при ровно одной строке `VERDICT: APPROVE` (простое Markdown-выделение вокруг строки допускается) и неизменности диффа после ревью.
6. `--task` не ограничивает запуск одной попыткой: если дневной провайдер остановился до завершения, та же явная задача повторяется на следующем доступном дневном провайдере; завершённая задача по-прежнему одна.
7. Патч ограничен путями `Sources/`, `Tests/`, `docs/` и корневыми документами (`README.md`, `TASKS.md`, `PROJECT_LOG.md`, `PRODUCT_BRIEF.md`, `FEATURE_ROADMAP.md`, `MARKET_RESEARCH.md`), не более 24 путей и 60 КБ; бинарные файлы, переименования, symlink и секреты отклоняются.

### Git, worktree и PR

- Состояние и рабочий worktree создаются вне репозитория: `~/.local/state/spog-opencode-daily/` (переопределяется `SPOG_DAILY_STATE_DIR`), права `0700`/`0600`.
- Исходный checkout и его незакоммиченные изменения не трогаются: оркестратор создаёт отдельный worktree на ветке `codex/opencode-daily-<дата>` от текущего `HEAD`.
- Запрещены работа в `main`/`master`, force-push и merge. Коммитятся только проверенные пути; push — обычный `git push -u origin <ветка>`.
- `gh pr create --draft` создаёт черновик; существующий PR обновляется только если он уже draft. Готовый (не draft) PR не изменяется. Нужен локальный `gh` с правами на репозиторий `Koika19/spog-mac`.
- Если `gh` или push не сработали, изменения откатываются, а ошибка фиксируется без печати секретов.

### Секреты и логи

- Секреты берутся только из локального OpenCode auth или переменных окружения; значения не читаются, не печатаются и не пишутся в репозиторий.
- В логах только метаданные: роль, `providerID/modelID`, статус, причина остановки. Содержимое промптов и ответов в лог не пишется.
- Плагин `.opencode/plugins/model-audit.js` пишет только `{providerID, modelID}` в приватный файл аудита; по нему проверяется, что OpenCode не подменил провайдера/модель.
- `opencode auth export` и другие команды, печатающие секреты, не используются.
- Единственная загружаемая копия GigaChat-плагина — проектная `.opencode/plugins/gigachat-plugin-v2.js`; глобальная копия и её backup перемещены в `~/.config/opencode/plugins-disabled/`, чтобы не было двойной регистрации. / The sole loaded GigaChat plugin copy is the project `.opencode/plugins/gigachat-plugin-v2.js`; the global copy and backup were moved to `~/.config/opencode/plugins-disabled/` to avoid double registration.

### Фактический статус на 2026-12-17

- Локальный OpenCode V2.5.1 найден (`/Applications/OpenCode.app/Contents/Resources/opencode-cli`); `--preflight` и `--standalone` используют один и тот же приватный сервер, поэтому список моделей актуален (`opencode --standalone models`). Реальный вызов `opencode/deepseek-v4.1-flash-free` успешен, аудит модели подтверждён.
- В локальном OpenCode auth сохранены `cohere`, `gemini`, `gigachat`, `github-copilot`, `opencode`, `openrouter` (значения не читались). Владелец подключил Cohere. На 2026-12-17 реально ответили `cohere/command-a-reasoning-08-2025` (координатор, разработчик), `cohere/command-a-plus-05-2026` (исследователь) и `cohere/north-mini-code-1.0` (проверка инструментов); полный тестовый цикл в временной копии прошёл через Cohere (координатор/исследователь/разработчик) и независимого reviewer `github-copilot`. OpenCode free в ходе проверок вернул дневной free-limit и был корректно помечен исчерпанным, после чего оркестратор перешёл на Cohere.
- Подключение приватного env-файла проверено 2026-12-17: файл и ссылка находятся вне репозитория, целевой файл принадлежит владельцу и имеет права `0600`; ключи не печатались. `--preflight` без inference: OpenRouter `READY` (live free-tier/quota и нулевая цена `:free` подтверждены endpoint-проверкой), Cohere `READY`, Gemini `READY` (владелец подтвердил `SPOG_GEMINI_FREE_CONFIRMED=true`), Cloudflare `READY` (владелец подтвердил `SPOG_CLOUDFLARE_FREE_CONFIRMED=true` и тариф Workers Free без платного overage). Cloudflare credentials доступны; раннер исключает модели, требующие платёжный метод (`kimi-k2.6/k2.7-code`, `glm-5.2/5.3/5.3-flash`, перечисленные DeepSeek V4, Inkling 2 Small). Ссылки: [Workers AI pricing](https://developers.cloudflare.com/workers-ai/platform/pricing/), [Gemini API pricing](https://ai.google.dev/gemini-api/docs/pricing). Живой inference не выполнялся.
- GitHub Copilot: официальный CLI `~/Library/Caches/copilot-sdk/cli/1.0.126-4/copilot` (1.0.126-4) реально отвечает в неинтерактивном режиме (`-p --output-format json --model auto`). В тестовом цикле он выполнил независимое ревью (`resolved mai-code-2-flash`) и вернул `VERDICT: APPROVE`; ранее вручную отвечали также `gpt-6-luna`. Он подключён как долгосрочный провайдер `github-copilot/auto`, но не остаётся единственным. Встроенный `github-copilot`-провайдер OpenCode по-прежнему отклоняет модели как unsupported/deprecated и не используется.
- GigaChat: официальный endpoint `api.giga.chat` не ответил с этого Mac (таймаут ~12 с), поэтому preflight пропускает его; старый `gigachat.devices.sberbank.ru` проходил проверку TLS только с встроенным CA-бандлом плагина и по документации Sber поддерживается только до 2026-12-24 включительно. [GigaChat API auth/endpoint](https://developers.sber.ru/docs/ru/gigachat/api/reference/rest/gigachat-api). Ограничение и временный override описаны выше и в разделе 2026-12-18. / GigaChat: official `api.giga.chat` times out from this Mac so preflight skipped it; legacy Sber host passed TLS verification only with the plugin's built-in CA bundle and is documented as supported only through 2026-12-24 inclusive.
- Полный тестовый запуск в временной копии (bare origin, локальный `gh`-перехватчик, свежий state) прошёл: задача → `swift build`/`swift test` → независимый `VERDICT: APPROVE` → коммит → push ветки → создание draft PR. Это проверка оркестратора, а не реальная задача продукта. Локальная сборка и тесты Swift проходят (`swift build`, `swift test`); unit-тестов оркестратора — 39 (2026-12-18).
- После подключения приватного env-файла OpenRouter прошёл `--preflight` 2026-12-17: endpoint подтвердил free-tier/quota и нулевую цену каталога `:free`. Это проверка метаданных/квоты, не inference и не гарантия будущей доступности.
- Gemini включён владельцем: `SPOG_GEMINI_FREE_CONFIRMED=true` добавлен в env-файл, `--preflight` показывает `READY`. Google документирует бесплатный тариф для выбранных моделей, но тариф проекта нельзя доказать только по API-ключу; владелец должен использовать выделенный проект AI Studio без Cloud Billing перед подтверждением. [Gemini API pricing](https://ai.google.dev/gemini-api/docs/pricing); [лимиты AI Studio](https://aistudio.google.com/rate-limit).


### Фактический статус на 2026-12-18

- Транспорт GigaChat переведён на документированный V2 hook `http.request` с областью `providerID: "gigachat"`; плагин сам назначает `event.response`. Прежний fetch-перехват был неэффективен для V2-трафика и удалён. Плагин использует встроенный `BUILTIN_CA_BUNDLE` для проверки TLS старого хоста; `GIGACHAT_VERIFY_SSL` не отключался.
- Устранена причина ложного повтора `provider.invalid-output` (`OpenAI Chat stream ended without finish_reason`, status 200): в ветке catch он ставил в `event.response` промис `createErrorResponse(...)` без `await`, и OpenCode пытался разбирать Promise как поток. Теперь `event.response = await createErrorResponse(...)`. / Fixed the false `provider.invalid-output` retry (`OpenAI Chat stream ended without finish_reason`, status 200): the catch branch assigned an un-awaited `createErrorResponse(...)` Promise to `event.response`, so OpenCode could not parse it as a stream. It now awaits the error response.
- После исправления и удаления временной диагностики: одиночный `--standalone run --model gigachat/GigaChat-2` без повторов ответил `OK` (status 200, cost 0); в другом одиночном запуске GigaChat вернул HTTP 429, и OpenCode завершился с `provider.rate-limit` status 429 без автоматического повтора. Регулярные быстрые серии тестовых запросов приводили к 429 — это ограничение GigaChat, не ошибка парсинга; не запускать GigaChat отдельно в продакшн-цикле. / After the fix and diagnostic cleanup, one standalone `GigaChat-2` call returned `OK` (status 200, cost 0) without retries; another returned HTTP 429 and OpenCode stopped with `provider.rate-limit` status 429 without automatic retry. Rapid burst tests hit 429, which is GigaChat's rate limit rather than a parsing bug.
- Модель `gigachat/GigaChat-2` отвечает через старый endpoint; `GigaChat-2-Lite` в отдельной проверке вернула 404. Официальный `api.giga.chat` с этого Mac по-прежнему недоступен по таймауту. Временный `GIGACHAT_API_URL` в приватном env-файле действует до 2026-12-24 включительно; после — проверить официальный endpoint. / `GigaChat-2` works via the legacy endpoint; `GigaChat-2-Lite` returned 404 in a separate probe. Official `api.giga.chat` still times out here. Temporary `GIGACHAT_API_URL` in the private env file is valid only through 2026-12-24 inclusive.
- Проверки 2026-12-18: 39 unit-тестов проходят; `python3 -m py_compile`, `bash -n`, `node --check`, `git diff --check` без ошибок; `--preflight` показывает все семь провайдеров `READY` (GigaChat через временный legacy endpoint, без model inference); упоминаний Qwen и Microsoft 365 Copilot в проекте и `~/.config/opencode` нет; временные диагностические файлы и `zz-trace.js` удалены. / Verified on 2026-12-18: 39 unit tests pass; `py_compile`, `bash -n`, `node --check`, and `git diff --check` are clean; `--preflight` reports all seven providers `READY` (GigaChat via the temporary legacy endpoint, no model inference); no Qwen or Microsoft 365 Copilot references remain in the project or `~/.config/opencode`; temporary diagnostics and `zz-trace.js` were removed.

## English

### What it is

One local Mac launch for daily work on bounded Spog Mac tasks. The owner starts the orchestrator manually; it loops through tasks, spends daily free limits of confirmed providers, runs checks, commits, pushes a branch, and opens/updates a **draft PR**. It never merges.

```bash
./scripts/opencode/run-daily.sh --preflight
./scripts/opencode/run-daily.sh
./scripts/opencode/run-daily.sh --model opencode/deepseek-v4.1-flash-free
./scripts/opencode/run-daily.sh --task "One bounded owner task"
```

On Mac, double-click `scripts/opencode/run-daily.command` in Finder for the one-press daily run: it opens Terminal with `caffeinate` and the same loop (safety bounds: 50 tasks or 720 minutes) until daily free limits end or open tasks finish. Re-running on the same day is safe: the ledger already marks exhausted providers and will not retry them.

Flags: `--preflight` (provider check only, no model requests), `--model provider/model` (preferred main daily model, default `opencode/deepseek-v4.1-flash-free`), `--task` (single explicit task), `--max-tasks` (default 50), `--max-minutes` (default 720), `--base` (draft PR base branch, default `main`).

### Provider key file

The runner automatically reads `~/.config/spog/providers.env` on each launch. Override the location with `SPOG_PROVIDER_ENV_FILE`. The file must be owned by the current user with `0600` permissions (no group/other access); it is parsed, never executed as shell code. Only approved provider variables are accepted; values are never printed, logged, or copied into the repository. Existing process environment variables take precedence. Format: `NAME='value'`, one entry per line.

The file keys are `OPENROUTER_API_KEY`, `COHERE_API_KEY`, `GEMINI_API_KEY`, `CLOUDFLARE_ACCOUNT_ID`, `CLOUDFLARE_API_TOKEN`, and `GIGACHAT_CREDENTIALS`, plus optional temporary `GIGACHAT_API_URL`. The Gemini key is also passed to OpenCode as `GOOGLE_GENERATIVE_AI_API_KEY`; the Cloudflare token is recognized as `CLOUDFLARE_API_TOKEN`; GigaChat credentials are passed to its plugin. Credentials do not confirm a free tier: Gemini separately requires `SPOG_GEMINI_FREE_CONFIRMED=true`, and Cloudflare requires `SPOG_CLOUDFLARE_FREE_CONFIRMED=true` after checking the plan and potential billing. Do not set these confirmations unless you have checked the terms.

### Providers and quotas

- **Daily free providers** (`opencode`, `cohere`, `openrouter`, `gemini`, `cloudflare`) are the primary work source.
  - `opencode`: only models listed by local `opencode --standalone models` with a `-free` suffix; on 401/402/403/429/limit/quota the provider is marked exhausted until the next day.
  - `cohere`: Cohere credentials come from local OpenCode auth or the private env file (owner-confirmed trial key). Models come from `opencode --standalone models`; tool-capable models come first because the main daily model also runs the `developer` role: `cohere/command-a-reasoning-08-2025`, `cohere/north-mini-code-1.0`, `cohere/north-mini-code-1-0`, then `cohere/command-a-plus-05-2026` and the rest. `command-a-plus` works well in tool-less roles, but at a tool-role step limit Cohere may reject `tool_choice`, so it is not the default first choice. Safety cap: `SPOG_COHERE_DAILY_REQUESTS` (default 40 requests/day); on 401/402/403/429/quota/billing/request failure the provider is marked exhausted until the next day. Disable with `SPOG_COHERE_ENABLED=0`.
  - `openrouter`: live fail-closed check of `https://openrouter.ai/api/v1/key` and `/api/v1/models` before every call. Requires `OPENROUTER_API_KEY` in the environment, `is_free_tier=true`, remaining daily free quota > 0, a `:free` model with zero prompt/completion price, text, and tools. On 403/429/network/uncertain pricing the provider is skipped until the next day.
  - `gemini`: only with owner confirmation `SPOG_GEMINI_FREE_CONFIRMED=true`, a stored key, and a Google AI Studio project on the Free tier with no linked Cloud Billing; an API key alone does not reveal the project's pricing tier. Check the selected model/project in [Gemini API pricing](https://ai.google.dev/gemini-api/docs/pricing) and [AI Studio rate limits](https://aistudio.google.com/rate-limit). Local cap `SPOG_GEMINI_DAILY_REQUESTS` (default 50); stop on quota errors.
  - `cloudflare` (Cloudflare Workers AI, **not** AI Gateway): only with owner confirmation `SPOG_CLOUDFLARE_FREE_CONFIRMED=true`, `CLOUDFLARE_ACCOUNT_ID` plus one of `CLOUDFLARE_API_KEY` / `CLOUDFLARE_WORKERS_AI_TOKEN` / `CLOUDFLARE_API_TOKEN` in the environment (set outside the repository), and `cloudflare-workers-ai/...` models listed by `opencode --standalone models`. Model preference: `@cf/openai/gpt-oss-120b`, `@cf/openai/gpt-oss-20b`, `@cf/meta/llama-4-scout-17b-16e-instruct`, then other models that do not require paid billing. Cloudflare's official pricing table says some models require a payment method even with the daily allocation; the runner excludes them (`kimi-k2.6/k2.7-code`, `glm-5.2/5.3/5.3-flash`, listed DeepSeek V4 models, and Inkling 2 Small). Safety cap: `SPOG_CLOUDFLARE_DAILY_REQUESTS` (default 40 requests/day); on 401/402/403/429/quota/billing the provider stops until the next day. Workers Free has 10,000 Neurons/day and then requests stop; Workers Paid bills overage. The owner must check their actual plan before enabling. AI Gateway is not enabled. Disable with `SPOG_CLOUDFLARE_ENABLED=0`.
- **Long-term providers** (`gigachat`, `github-copilot`) run only in a cycle where a daily provider has already succeeded. They never run alone: when daily providers are exhausted or unavailable, the task loop stops.
- Paid fallback, auto top-up, credit purchases, and tariff changes are prohibited. The single owner-authorized exception is the stop notice below.

### Stop notice via GigaChat

When daily free limits run out after real work (daily providers were used and become unavailable), **one fixed stop notice** may be sent via the cheapest listed GigaChat model (preference: `gigachat/GigaChat-2-Lite`, then `GigaChat`, `GigaChat-2`, ...).

- Fixed Russian/English text: work stopped because daily free-model limits are exhausted or unavailable; no task work continues.
- No repository files, tasks, diffs, or secrets are sent; the `notifier` agent has no tool permissions; no retries or fallback.
- At most once per day; if GigaChat is unavailable or the call fails, it is not retried. A quick unauthenticated HTTPS reachability check runs first; when the endpoint is unavailable, the provider is skipped and `sent=false` with the reason is recorded in the ledger/summary.
- The runner does not select or buy a tariff and does not top up GigaChat. The owner configures the account/tariff in GigaChat; "cheapest plan" assumes the minimal active paid plan in that account. Disable with `SPOG_GIGACHAT_STOP_NOTICE=0`. The plugin uses `GIGACHAT_API_URL` (default `https://api.giga.chat/v1`); the official host times out from this Mac, so the private env file temporarily sets Sber's legacy host `https://gigachat.devices.sberbank.ru/api/v1`, documented by Sber as supported only through 2026-12-24 inclusive. Recheck the official endpoint and remove the temporary override after that date.
- The notice text and send status are always recorded in local `summary-<date>.md` and `runner.log`.

### Roles and checks

1. `coordinator` selects one bounded task from the attached context (`TASKS.md`, owner request, rules, already-attempted list) without calling tools; otherwise replies `NO_TASK`.
2. `researcher` writes a short summary from the attached context only, with no tools and no invented sources; another daily provider/model is used when available.
3. `developer` implements the task with file tools only (up to 16 steps); shell/network/MCP/subagents are denied. The orchestrator code picks the provider/model, not the model itself.
4. Local checks without API secrets: `swift build` and `swift test` in the isolated worktree. Failures return to the developer for fixes (up to two attempts).
5. `reviewer` is an independent model from a **different** provider and model, read-only. A PR requires exactly one `VERDICT: APPROVE` (simple Markdown emphasis around the line is tolerated) and an unchanged diff after review.
6. `--task` does not limit the run to one attempt: if a daily provider stops before completion, the same explicit task is retried on the next available daily provider; at most one task is completed.
7. Patch allowlist: `Sources/`, `Tests/`, `docs/`, and exact root docs (`README.md`, `TASKS.md`, `PROJECT_LOG.md`, `PRODUCT_BRIEF.md`, `FEATURE_ROADMAP.md`, `MARKET_RESEARCH.md`), at most 24 paths and 60 KB; binary files, renames, symlinks, and secrets are rejected.

### Git, worktree, and PR

- State and the working worktree live outside the repository: `~/.local/state/spog-opencode-daily/` (override `SPOG_DAILY_STATE_DIR`), modes `0700`/`0600`.
- The caller checkout and its uncommitted changes are untouched: the runner creates a separate worktree on branch `codex/opencode-daily-<date>` from current `HEAD`.
- No work on `main`/`master`, no force-push, no merge. Only inspected paths are committed; push is a normal `git push -u origin <branch>`.
- `gh pr create --draft` opens a draft PR; an existing PR is updated only if it is already a draft. A ready (non-draft) PR is left untouched. Local `gh` must have access to `Koika19/spog-mac`.
- If push or `gh` fails, changes are rolled back and the failure is recorded without printing secrets.

### Secrets and logs

- Secrets come only from local OpenCode auth or environment variables; values are never read, printed, or written into the repository.
- Logs contain only metadata: role, `providerID/modelID`, status, stop reason. Prompt/response contents are not logged.
- `.opencode/plugins/model-audit.js` writes only `{providerID, modelID}` to a private audit file; the runner uses it to verify OpenCode did not switch provider/model.
- `opencode auth export` and other commands that print secrets are not used.
- The sole loaded GigaChat plugin copy is the project `.opencode/plugins/gigachat-plugin-v2.js`; the global copy and its backup were moved to `~/.config/opencode/plugins-disabled/` to avoid double registration.

### Observed status on 2026-12-17

- Local OpenCode V2.5.1 was found (`/Applications/OpenCode.app/Contents/Resources/opencode-cli`); `--preflight` and `--standalone` share the same private server, so the model catalog is current (`opencode --standalone models`). A real `opencode/deepseek-v4.1-flash-free` call succeeded with model audit confirmed.
- Local OpenCode auth has stored `cohere`, `gemini`, `gigachat`, `github-copilot`, `opencode`, `openrouter` entries (values were not read). The owner connected Cohere. On 2026-12-17, `cohere/command-a-reasoning-08-2025` (coordinator, developer), `cohere/command-a-plus-05-2026` (researcher), and `cohere/north-mini-code-1.0` (tool probe) returned real answers; a full temp-copy cycle ran through Cohere (coordinator/researcher/developer) and an independent `github-copilot` reviewer. OpenCode free returned its daily free-limit during verification and was correctly marked exhausted, after which the runner moved to Cohere.
- Private provider env-file loading was checked on 2026-12-17: the file and link are outside the repository, the target is owner-only (`0600`), and no keys were printed. `--preflight` (no inference): OpenRouter `READY` (live endpoint confirmed free-tier/quota and zero-priced `:free` catalog), Cohere `READY`, Gemini `READY` (owner confirmed `SPOG_GEMINI_FREE_CONFIRMED=true`), Cloudflare `READY` (owner confirmed `SPOG_CLOUDFLARE_FREE_CONFIRMED=true` and Workers Free plan without paid overage). Cloudflare credentials present; the runner filters models Cloudflare documents as requiring paid billing (`kimi-k2.6/k2.7-code`, `glm-5.2/5.3/5.3-flash`, listed DeepSeek V4, Inkling 2 Small). No model inference was performed.
- GitHub Copilot: the official CLI `~/Library/Caches/copilot-sdk/cli/1.0.126-4/copilot` (1.0.126-4) answers in non-interactive mode (`-p --output-format json --model auto`). In the temp test cycle it performed the independent review (`resolved mai-code-2-flash`) and returned `VERDICT: APPROVE`; manual probes also answered via `gpt-6-luna`. It is integrated as long-term `github-copilot/auto` but never the only provider. OpenCode's built-in `github-copilot` provider still rejects models as unsupported/deprecated and is unused.
- GigaChat: official `api.giga.chat` did not answer from this Mac (timeout ~12 s), so preflight skipped it; legacy `gigachat.devices.sberbank.ru` passed TLS verification only with the plugin's built-in CA bundle and Sber documents it as supported only through 2026-12-24 inclusive. [GigaChat API auth/endpoint](https://developers.sber.ru/docs/ru/gigachat/api/reference/rest/gigachat-api). Temporary override and limitation are described above and in the 2026-12-18 section.
- A full temp-copy test run (bare origin, local `gh` interceptor, fresh state) passed: task → `swift build`/`swift test` → independent `VERDICT: APPROVE` → commit → branch push → draft PR creation. This validates the orchestrator, not a real product task. Local Swift build/tests pass (`swift build`, `swift test`); the orchestrator has 39 unit tests (2026-12-18).
- After connecting the private env file, OpenRouter passed `--preflight` on 2026-12-17: the endpoint confirmed free-tier/quota and zero-priced `:free` catalog. This checks metadata/quota, not inference or future availability.
- Gemini is now enabled by the owner: `SPOG_GEMINI_FREE_CONFIRMED=true` was added to the env file, and `--preflight` reports `READY`. Google documents a free tier for selected models, but a project tier cannot be proven from an API key alone; the owner must use a dedicated AI Studio project without Cloud Billing before confirming it. [Gemini API pricing](https://ai.google.dev/gemini-api/docs/pricing); [AI Studio rate limits](https://aistudio.google.com/rate-limit).

### Observed status on 2026-12-18

- GigaChat transport now uses the documented V2 `http.request` hook scoped by `providerID: "gigachat"`, with the plugin assigning `event.response`. The earlier fetch interception did not apply to V2 provider traffic and was removed. The plugin verifies TLS with the built-in `BUILTIN_CA_BUNDLE` for the legacy host; `GIGACHAT_VERIFY_SSL` remains enabled.
- Fixed the cause of the false `provider.invalid-output` retry (`OpenAI Chat stream ended without finish_reason`, status 200): the catch branch assigned an un-awaited `createErrorResponse(...)` Promise to `event.response`, so OpenCode tried to parse a Promise as a stream. It now sets `event.response = await createErrorResponse(...)`.
- After the fix and removal of temporary diagnostics, one standalone `--standalone run --model gigachat/GigaChat-2` call returned `OK` (status 200, cost 0) without retries; another returned HTTP 429 and OpenCode stopped with `provider.rate-limit` status 429 without automatic retry. Rapid test bursts hit GigaChat's HTTP 429 rate limit, which is not a parsing bug; GigaChat still must never run alone in the production cycle.
- `gigachat/GigaChat-2` works through the legacy endpoint; `GigaChat-2-Lite` returned 404 in a separate probe. Official `api.giga.chat` still times out from this Mac. The temporary `GIGACHAT_API_URL` in the private env file is valid only through 2026-12-24 inclusive; recheck the official endpoint afterwards.
- Verified on 2026-12-18: 39 unit tests pass; `py_compile`, `bash -n`, `node --check`, and `git diff --check` are clean; `--preflight` reports all seven providers `READY` (GigaChat via the temporary legacy endpoint, no model inference); no Qwen or Microsoft 365 Copilot references remain in the project or `~/.config/opencode`; temporary diagnostics and `zz-trace.js` were removed.
