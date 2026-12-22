<p align="center">
  <img src="assets/spog-mac-icon.png" alt="Иконка Spog Mac — концепт" width="132">
</p>

<h1 align="center">Spog Mac</h1>

<p align="center">
  <strong>Одна понятная программа для повседневных дел на Mac.</strong><br>
  <em>One approachable app for everyday Mac tasks.</em>
</p>

<p align="center">Для студентов и людей, которым хочется меньше настроек и отдельных приложений.</p>
<p align="center"><em>For students and anyone who wants fewer apps and less setup.</em></p>

---

## Идея / The idea

**Spog Mac** — задумка лёгкого рабочего набора для тех, кто хочет открыть одно приложение и быстро найти нужное: собрать учебный семестр, понять что важнее сегодня, запустить таймер, записать мысль или выполнить простое действие на Mac. Не нужно быть техническим специалистом или вручную собирать сложную систему. Человек сможет включить только нужные модули, а остальное убрать.

**Spog Mac** is a concept for a lightweight everyday workspace: open one app to organize a semester, see today's priorities, start a timer, capture a note, or handle a simple Mac task. It should not require technical knowledge or a carefully assembled tool stack. People can keep the modules they need and hide the rest.

Это направление, которое мы проверяем, а не уже готовый продукт. Цель — сделать базовые задачи понятнее; Spog не обещает заменить профессиональные инструменты для каждой сложной задачи.

This is a direction we are validating, not a finished product. The goal is to make common tasks easier; Spog does not claim to replace specialist tools for every advanced workflow.

## Что хотим собрать / What we may bring together

| ✦ Раздел / Area | Примеры / Examples |
| --- | --- |
| ◷ Фокус и отдых / Focus & breaks | Гибкий таймер, необязательный Pomodoro, напоминания о перерыве для глаз. / Flexible timer, optional Pomodoro, eye-rest break reminders. |
| ▦ Планирование / Planning | Главный кандидат — учебный семестр: предметы, экзамены, зачёты, курсовые, сроки и простой список важного на сегодня/неделю. / Main candidate: a semester planner for classes, exams, tests, coursework, deadlines, and a clear today/this-week priority list. |
| ♫ Атмосфера / Sound | Фоновые звуки, личные плейлисты и таймер воспроизведения. / Ambient sound, personal playlists, playback timer. |
| ⌘ Удобства Mac / Mac helpers | Выбор стороны ленты Stage Manager, полезные команды мыши и окон, камера-зеркальце по нажатию. / Stage Manager strip side choice, useful mouse and window controls, on-demand camera mirror. |
| ◉ Медиа и документы / Media & documents | Поэтапно изучить простые операции с PDF, Office-файлами, фото и видео. Полноценные редакторы — отдельная большая задача. / Explore basic PDF, Office, photo, and video workflows in stages. Full editors are a separate major effort. |
| ✧ Дополнительно / More | Цитаты-настроения, опциональный Liquid Glass, эквалайзер и AI-помощник — только после проверки спроса, доступности и безопасности. / Quote cards, optional Liquid Glass, equalizer, and AI helper—only after validating demand, feasibility, and safety. |

**Всё перечисленное — планы и кандидаты, не функции готового приложения.** Настройки должны оставаться простыми: выключенные модули не должны незаметно работать в фоне.

**Everything above is planned or under consideration, not implemented app functionality.** Settings should stay simple, and disabled modules should not run invisibly in the background.

## Сначала Mac, затем — если получится / Mac first, then possible expansion

Первая проверяемая версия нацелена на Mac. В `Package.swift` объявлен минимум **macOS 13.0** (Swift tools 5.9), а 2026-12-20 сборка и тесты проверены на этом Mac (macOS 27.3, arm64, Xcode 27.2, Swift 6.4.2); кросс-компиляция под `x86_64-apple-macosx13.0` прошла, но запуск на реальном Intel Mac и на macOS 13 не проверялся. Подробности и ограничения — в [docs/PLATFORM_MATRIX.md](docs/PLATFORM_MATRIX.md). Разные модули могут иметь разные требования.

The first version under consideration targets Mac. `Package.swift` declares a minimum of **macOS 13.0** (Swift tools 5.9). On 2026-12-20 build and tests were verified on this Mac (macOS 27.3, arm64, Xcode 27.2, Swift 6.4.2); cross-compilation for `x86_64-apple-macosx13.0` succeeded, but runtime on actual Intel hardware and macOS 13 has not been verified. See [docs/PLATFORM_MATRIX.md](docs/PLATFORM_MATRIX.md) for details and limits. Individual modules may have different requirements.

Позже хотим изучить версии для **Windows и Linux**, а также **Android, iOS и iPadOS**. На телефонах и планшетах интерфейс может быть адаптирован под короткие действия и маленький экран, а не копировать Mac-версию. Поддержка этих платформ пока не начата и не гарантируется.

Later, we want to explore **Windows and Linux**, plus **Android, iOS, and iPadOS**. Phone and tablet interfaces may focus on quick tasks and smaller screens instead of copying the Mac layout. Work on those platforms has not started and is not guaranteed.

## Как будем решать, что делать дальше / How we choose what to build

1. Сверять идеи с реальными задачами студентов и пользователей, которым важна простота.
2. Проверить конкурентов, безопасность, доступность и совместимость Mac.
3. Сначала сделать один небольшой сценарий и проверить его.
4. Расширять набор только если он остаётся быстрым, понятным и полезным.

1. Check real workflows among students and people who value simplicity.
2. Review alternatives, security, accessibility, and Mac compatibility.
3. Build and verify one small workflow first.
4. Expand only if the product remains fast, clear, and useful.

## Запуск / Run

```sh
swift build          # собрать пакет / build the package
swift test           # тесты ядра / core tests
scripts/build_app.sh # собрать build/Spog Mac.app / build the .app bundle
open "build/Spog Mac.app"
```

`swift run SpogMacApp` запускает голый бинарник без bundle: macOS помечает его как `BackgroundOnly`, и обычного окна приложения не будет. Для запуска используйте `scripts/build_app.sh`. Бандл подписан ad-hoc только для локального запуска и не нотаризован.

`swift run SpogMacApp` starts a bare binary without a bundle: macOS registers it as `BackgroundOnly`, so there is no normal app window. Use `scripts/build_app.sh` to launch it. The app bundle is ad-hoc signed for local use only and is not notarized.

Если папка проекта синхронизируется через iCloud/Finder, система может заново добавить extended attributes после подписи, и `codesign --verify` будет ругаться на `detritus not allowed`. Локальный запуск при этом работает; для строгой проверки перенесите `Spog Mac.app` в несинхронизируемую папку. / If the project folder is iCloud/Finder-synced, macOS may re-add extended attributes after signing, so `codesign --verify` reports `detritus not allowed`. Local launch still works; for a strict check, move `Spog Mac.app` to an unsynced folder.

## Статус / Status

**Ранний этап: локальный прототип планера и проверка первой задачи.** В репозитории есть исходники Swift-прототипа (`Sources/SpogMacCore`, `Sources/SpogMacApp`): добавление предметов и заданий (экзамен, зачёт, курсовая), сроки, статусы и список важного на 7 дней с локальным хранением в `planner.json` в Application Support; интерфейс и сообщения планера локализованы на русский и английский с английским fallback (PR #26 смержен). 2026-12-21 `swift build` и `swift test` (9 XCTest) проходят на этом Mac (macOS 27.3, arm64); `scripts/build_app.sh` собирает локальный ad-hoc подписанный `build/Spog Mac.app` (не нотаризован), App Sandbox/entitlements, проверки на реальном Intel Mac и на macOS 13, а также остальных функций и платформ пока нет. Спрос и цена не подтверждены; смотрите [TASKS.md](TASKS.md), [PROJECT_LOG.md](PROJECT_LOG.md) и [docs/PLATFORM_MATRIX.md](docs/PLATFORM_MATRIX.md).

**Early stage: local planner prototype and first-task validation.** The repository contains Swift prototype sources (`Sources/SpogMacCore`, `Sources/SpogMacApp`): adding courses and tasks (exam, test, coursework), deadlines, statuses, and a 7-day priority list with local storage in `planner.json` under Application Support; planner UI and messages are localized into Russian and English with English fallback (PR #26 merged). On 2026-12-21 `swift build` and `swift test` (9 XCTest) pass on this Mac (macOS 27.3, arm64); `scripts/build_app.sh` builds a local ad-hoc signed `build/Spog Mac.app` (not notarized); App Sandbox/entitlements, runtime verification on actual Intel hardware or macOS 13, and other features/platforms are still absent. Demand and pricing remain unverified; see [TASKS.md](TASKS.md), [PROJECT_LOG.md](PROJECT_LOG.md), and [docs/PLATFORM_MATRIX.md](docs/PLATFORM_MATRIX.md).

## Дополнительные инструменты Mac / Additional Mac tools

- **Буфер** включается вручную в разделе «Буфер обмена». История хранится в памяти приложения, очищается при отключении и ограничена выбранным сроком. Фильтр секретов может ошибаться. Экспорт создаёт JSON с текстом буфера только после подтверждения. / Clipboard history is opt-in, held in memory, cleared when disabled, and limited by the selected retention period. Secret filtering is best effort. Export writes clipboard text to JSON only after confirmation.
- **Атмосфера** воспроизводит локально сгенерированный шум и дождь, поддерживает громкость, пресеты и таймер остановки. / Atmosphere plays locally generated noise and rain with volume, presets and a stop timer.
- **Главная** содержит раскрываемый обзор учёбы, быструю заметку и отключаемую цитату дня. В настройках можно отдельно переносить заметки и расписание файлами JSON. / Home includes an expandable study overview, quick notes and an optional daily quote. Settings also supports separate JSON transfers for notes and schedules.

## Лицензия / License

Исходный код и документация Spog Mac распространяются по лицензии **MIT** — можно использовать, изменять, публиковать и распространять, в том числе в закрытых проектах, при сохранении уведомления об авторских правах и текста лицензии. Полный текст: [LICENSE](LICENSE). Сторонние компоненты и их лицензии перечислены в [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

Original Spog Mac code and documentation are released under the **MIT License** — use, modify, publish, and distribute freely, including in closed-source projects, as long as the copyright notice and license text are kept. Full text: [LICENSE](LICENSE). Third-party components and their licenses are listed in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

## Дневник и планы / Project files

- [PROJECT_LOG.md](PROJECT_LOG.md) — решения и перенос контекста / decisions and handoff
- [FEATURE_ROADMAP.md](FEATURE_ROADMAP.md) — очередность функций и критерии / feature order and criteria
- [TASKS.md](TASKS.md) — очередь задач агентам / agent task queue
- [PRODUCT_BRIEF.md](PRODUCT_BRIEF.md) — аудитория и продуктовые гипотезы / audience and product hypotheses
- [MARKET_RESEARCH.md](MARKET_RESEARCH.md) — источники, аналоги и пробелы / sources, alternatives and evidence gaps
- [SECURITY.md](SECURITY.md) — план снижения рисков / risk-reduction plan
- [AGENTS.md](AGENTS.md) — правила работы / agent rules
- [docs/LOCAL_OPENCODE_DAILY.md](docs/LOCAL_OPENCODE_DAILY.md) — локальный ежедневный запуск OpenCode / local daily OpenCode runner

<details>
<summary>Принципы / Principles</summary>

- Писать просто и объяснять разрешения понятным языком. / Use plain language and explain permissions clearly.
- Сначала лёгкие базовые сценарии; сложные редакторы и системные функции — позже. / Start with light everyday tasks; complex editors and system features come later.
- Защищать личные данные и не обещать абсолютную безопасность. / Protect personal data without claiming absolute security.
- Проверять поддержку каждой версии macOS и платформы отдельно. / Verify each macOS version and platform separately.
- Не обещать доказанный спрос или коммерческий успех без подтверждений. / Do not claim validated demand or commercial success without evidence.

</details>

<p align="center"><sub>Иконка — временная. Анимированный GIF добавим после появления проверенного интерфейса. / The icon is temporary. An animated GIF will follow once a real interface has been validated.</sub></p>
