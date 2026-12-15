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

## Прототип планера семестра / Semester planner prototype

В репозитории есть ограниченный SwiftUI-прототип: предметы, экзамены,
зачёты и курсовые со сроком и статусом, списки «сегодня» и «на этой неделе».
Примерные записи демонстрационные; новые и изменённые данные хранятся локально
в `UserDefaults`. Сеть, учётная запись и фоновые задачи не используются.

Собрать и проверить на Mac с установленным Swift:

```sh
swift test
swift build --target SpogMac
swift run SpogMac
```

GitHub Actions собирает и тестирует прототип на стандартных macOS runner для
Apple Silicon и Intel. Сам факт успешной сборки на актуальном runner не
подтверждает запуск на старых версиях macOS; Swift Package объявляет target
macOS 11, но запуск на macOS 11 отдельно не проверен. Спрос на сценарий также
не подтверждён.

The repository contains a bounded SwiftUI prototype: courses, exams, tests,
and coursework with due dates and statuses, plus today and this-week lists.
Seed entries are synthetic; new and updated data is stored locally in
`UserDefaults`. No network, account, or background task is used.

Build and test on a Mac with Swift installed:

```sh
swift test
swift build --target SpogMac
swift run SpogMac
```

GitHub Actions builds and tests the prototype on standard macOS runners for
Apple Silicon and Intel. A successful build on current runners does not prove
compatibility with older macOS releases; the Swift Package declares macOS 11
as its deployment target, but runtime on macOS 11 has not been tested. Demand
for this workflow remains unvalidated.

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

Первая проверяемая версия нацелена на Mac. Минимальная версия macOS и список совместимых моделей ещё не определены: агенты должны проверить сборку, Intel и Apple Silicon и предложить обоснованный минимум. Разные модули могут иметь разные требования.

The first version under consideration targets Mac. The minimum macOS version and compatible Mac models are not decided yet: agents must check the build, Intel and Apple Silicon, and recommend a justified baseline. Individual modules may have different requirements.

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

## Статус / Status

**Ранний этап: подготовка и проверка первой задачи.** Код приложения ещё не добавлен. Ни минимальная macOS, ни будущие платформы, ни спрос, ни цена не подтверждены.

**Early stage: preparing and validating the first task.** No app code has been added. Minimum macOS, future platforms, demand, and pricing are not yet confirmed.

## Дневник и планы / Project files

- [PROJECT_LOG.md](PROJECT_LOG.md) — решения и перенос контекста / decisions and handoff
- [FEATURE_ROADMAP.md](FEATURE_ROADMAP.md) — очередность функций и критерии / feature order and criteria
- [TASKS.md](TASKS.md) — очередь задач агентам / agent task queue
- [PRODUCT_BRIEF.md](PRODUCT_BRIEF.md) — аудитория и продуктовые гипотезы / audience and product hypotheses
- [MARKET_RESEARCH.md](MARKET_RESEARCH.md) — источники, аналоги и пробелы / sources, alternatives and evidence gaps
- [SECURITY.md](SECURITY.md) — план снижения рисков / risk-reduction plan
- [AGENTS.md](AGENTS.md) — правила работы / agent rules

<details>
<summary>Принципы / Principles</summary>

- Писать просто и объяснять разрешения понятным языком. / Use plain language and explain permissions clearly.
- Сначала лёгкие базовые сценарии; сложные редакторы и системные функции — позже. / Start with light everyday tasks; complex editors and system features come later.
- Защищать личные данные и не обещать абсолютную безопасность. / Protect personal data without claiming absolute security.
- Проверять поддержку каждой версии macOS и платформы отдельно. / Verify each macOS version and platform separately.
- Не обещать доказанный спрос или коммерческий успех без подтверждений. / Do not claim validated demand or commercial success without evidence.

</details>

<p align="center"><sub>Иконка — временная. Анимированный GIF добавим после появления проверенного интерфейса. / The icon is temporary. An animated GIF will follow once a real interface has been validated.</sub></p>
