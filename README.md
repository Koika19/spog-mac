<p align="center">
  <img src="assets/spog-mac-icon.png" alt="Временная иконка Spog Mac" width="160">
</p>

<h1 align="center">Spog Mac</h1>

<p align="center">
  <strong>Меньше трения в ежедневной работе на Mac.</strong><br>
  <em>Less friction in everyday Mac work.</em>
</p>

<p align="center">Нативные утилиты · модульный подход · поддержка старых Mac — цель проекта</p>
<p align="center"><em>Native utilities · modular by design · older Mac support is a project goal</em></p>

---

## О проекте / About

**Spog Mac** — проект лёгкого рабочего пространства для Mac. Пользователь сможет оставить только нужные модули: таймеры и перерывы, планер и заметки, звуки, быстрые системные инструменты и другие проверенные функции.

**Spog Mac** explores a lightweight Mac workspace. People should be able to keep only the modules they use: timers and breaks, planning and notes, sound, practical system utilities, and other validated workflows.

Мы хотим сделать продукт удобным, доступным и международным. Это цель, а не утверждение, что приложение уже создано или доказало спрос.

We aim for a convenient, affordable product for a global audience. That is a goal, not a claim that the app is built or that demand has been proven.

## Что рассматриваем / What we are exploring

| Направление / Area | Идеи / Candidates |
| --- | --- |
| Фокус / Focus | Гибкие интервалы работы и отдыха, Pomodoro как необязательный пресет, таймер задач и напоминания дать отдых глазам. / Flexible work and break intervals, optional Pomodoro preset, task timer, and eye-rest reminders. |
| Планирование / Planning | Почасовой планер, календарный вид, локальные Markdown-заметки и поиск. / Hourly planner, calendar view, local Markdown notes and search. |
| Звуки / Sound | Фоновые звуки, личные плейлисты и таймер воспроизведения. / Ambient sounds, personal playlists and a playback timer. |
| Утилиты Mac / Mac utilities | Камера-зеркальце по нажатию, удобные команды для мыши и окон. / On-demand camera mirror, useful mouse and window controls. |
| Аудио / Audio | Эквалайзер с пресетами для выбранных приложений — после проверки технических ограничений macOS. / App-specific equalizer presets, pending macOS feasibility work. |
| Помощник / Assistant | Простой AI-помощник, выключенный по умолчанию и работающий только по запросу. / A simple AI helper, off by default and used only on request. |

Это кандидаты для поэтапной проверки, а не список функций, уже реализованных в приложении. Ненужные модули должны отключаться без фоновых задач и сетевой активности.

These are candidates for staged validation, not features already implemented. Disabled modules should not run background tasks or use the network.

## Очередность / Roadmap

1. Уточнить реальные задачи пользователей, сравнить альтернативы и проверить совместимость Mac.
2. Создать один маленький прототип: оболочка модулей и один ежедневный сценарий.
3. Добавить основу локализации; перевести стабильный интерфейс.
4. Расширять продукт по одному модулю, проверяя производительность, приватность и старые версии macOS.

1. Identify recurring user workflows, compare alternatives, and check Mac compatibility.
2. Build one small prototype: a modular shell and one daily workflow.
3. Add localization infrastructure and translate a stable interface.
4. Expand one module at a time, checking performance, privacy, and older macOS.

## Языки / Languages

Сохраняем русский и английский. Целевой список: турецкий, армянский, французский, немецкий, португальский, испанский, японский, китайский и корейский. Региональные варианты и следующая возможная волна — в [FEATURE_ROADMAP.md](FEATURE_ROADMAP.md). Переводы должны пройти проверку носителями языка.

Russian and English stay. The requested target set also includes Turkish, Armenian, French, German, Portuguese, Spanish, Japanese, Chinese, and Korean. Regional variants and a possible next wave are listed in the roadmap. Translations need native review.

## Статус / Status

**Ранний этап: исследование и подготовка прототипа.** В репозитории пока нет кода приложения. MVP, рынок, цена, минимальная поддерживаемая macOS и фактическое потребление ресурсов ещё не подтверждены.

**Early stage: research and prototype preparation.** This repository does not yet contain app code. The MVP, market, pricing, minimum supported macOS, and resource use remain unvalidated.

## Документы / Project files

- [PROJECT_LOG.md](PROJECT_LOG.md) — решения, история и переносимый контекст / decisions, history and handoff
- [FEATURE_ROADMAP.md](FEATURE_ROADMAP.md) — очередность, сложность и критерии / order, effort and acceptance criteria
- [TASKS.md](TASKS.md) — конкретная очередь агентов / agent task queue
- [PRODUCT_BRIEF.md](PRODUCT_BRIEF.md) — аудитория и продуктовые гипотезы / audience and product hypotheses
- [MARKET_RESEARCH.md](MARKET_RESEARCH.md) — источники, аналоги и ограничения данных / sources, alternatives and evidence limits
- [AGENTS.md](AGENTS.md) — правила работы / agent rules

## Принципы / Principles

- Сначала один полезный ежедневный сценарий, затем рост набора функций. / One useful daily workflow first, then expand.
- Модули отключаемые; чувствительные данные по возможности остаются локально. / Modules are disableable; sensitive data stays local where practical.
- Старые Mac учитываются, но минимум macOS проверяется для каждой функции. / Older Macs matter, but each feature's minimum macOS must be verified.
- Не обещаем улучшение здоровья, производительности, спроса или коммерческого успеха без доказательств. / No unsupported claims about health, productivity, demand, or commercial success.
- Никаких платных API в агентских задачах без явного согласования; не помещать секреты в приложение. / No paid APIs in agent work without explicit approval; never embed secrets in the app.
- Создаём свой код, тексты и визуальный стиль. / Build original code, writing and visual identity.

Иконка вверху временная, для первого этапа. / The icon above is temporary and approved for the first stage.
