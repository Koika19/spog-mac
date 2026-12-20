# Исследование аудитории: планеры и простота / Audience research: planners and simplicity

**Срез / Snapshot:** 2026-12-20. Только публичные данные App Store (US).

**Snapshot:** 2026-12-20. Public App Store (US) data only.

Это начальное публичное исследование, а не репрезентативный опрос, не интервью и не доказательство спроса. Интервью не выдумывались, пользователи не опрашивались и с ними не связывались. / This is initial public research, not a representative survey, interview study, or proof of demand. No interviews were invented and no users were contacted.

## Метод и источники / Method and sources

- Использованы публичные Apple iTunes Search/Lookup API и RSS-лента отзывов App Store: [Search API](https://itunes.apple.com/search?term=student%20planner&entity=software&country=us), [Lookup API](https://itunes.apple.com/lookup?id=910639339,303490844,1465687472,1278178608,1499198946,1480220328,572688855,1232780281,904237743,626144601,909319292,1212616790&country=us), [пример RSS-отзывов](https://itunes.apple.com/us/rss/customerreviews/page=1/id=1465687472/sortby=mostrecent/json).
- Проверены 12 приложений; для 11 удалось получить отзывы (Things 3 RSS не ответил 2026-12-20). Просмотрено до 3 страниц последних отзывов на приложение, всего 1 550 записей; даты отзывов в выборке — 2021-03-14…2026-12-18, большинство относится к 2026 году. / Queried 12 apps; reviews were retrieved for 11 (Things 3 RSS failed on 2026-12-20). Up to 3 pages of recent reviews per app, 1,550 records total; review dates range 2021-03-14…2026-12-18, mostly 2026.
- Отзывы — публичные, самовыбранные пользователями App Store; имена авторов в отчёт не переносились и не использовались для выводов о поле, возрасте или доходе. Демография учитывается только там, где автор явно назвал себя (например, «college student», «mom», «ADHD»); это единичные сигналы, а не доля аудитории. / Reviews are public and self-selected; author names were not copied into this report or used to infer gender, age, or income. Demographics appear only when a reviewer explicitly self-identified (for example, “college student”, “mom”, “ADHD”); these are individual signals, not population shares.
- Агрегированные рейтинги ниже — состояние US App Store на дату среза 2026-12-20 (число оценок меняется); они не отражают только студентов или пользователей Mac. / Aggregate ratings below are the US App Store snapshot on 2026-12-20 (rating counts change over time); they do not represent students or Mac users specifically.

| Приложение / App | US App Store ID | Рейтинг (число оценок) / Rating (count) |
| --- | --- | --- |
| My Study Life - School Planner | 910639339 | 4.49 (6 246) |
| myHomework Student Planner | 303490844 | 4.53 (4 313) |
| School Assistant – Planner | 1465687472 | 4.77 (4 847) |
| Power Planner: Homework & More | 1278178608 | 4.82 (1 746) |
| Structured: Daily Planner Todo | 1499198946 | 4.79 (170 240) |
| Tiimo: To-Do List Planner | 1480220328 | 4.60 (22 902) |
| Todoist: To Do List & Calendar | 572688855 | 4.80 (131 825) |
| Notion: Notes, Tasks, AI | 1232780281 | 4.77 (90 967) |
| Things 3 | 904237743 | 4.82 (28 212), платное / paid $9.99 |
| TickTick:To-Do List & Calendar | 626144601 | 4.86 (47 624) |
| Google Calendar: Get Organized | 909319292 | 4.53 (133 274) |
| Microsoft To Do | 1212616790 | 4.72 (271 954) |

## Что видно в отзывах / What the reviews show

### 1. Учебные задачи и видимость сроков / Academic tasks and deadline visibility

Студенты явно пишут о семестре, заданиях, экзаменах и дедлайнах; им важны обзор и напоминания. / Reviewers who explicitly identify as students write about semesters, assignments, exams, and deadlines; overview and reminders matter to them.

| Приложение и дата / App and date | Оценка / Rating | Наблюдение (кратко) / Observation (short) | Ограничение / Limit |
| --- | --- | --- | --- |
| School Assistant, 2026-12-17 | 5 | «Using this app is so simple and quick for me»; автор пишет, что пользуется приложением со школы и теперь учится в колледже. / Reviewer describes switching from paper planners and using it since high school, now in college. | Один отзыв; не оценка всех студентов. / One review; not an estimate for all students. |
| Power Planner, 2026-12-13 | 5 | Автор нашёл приложение на первом курсе и с тех пор пользуется им для заданий и сроков. / Reviewer found it as a freshman and still uses it for assignments and due dates. | Самоотбор пользователей приложения. / Self-selected users of one app. |
| myHomework, 2026-02-17 | 5 | «I’m a college student with ADHD… makes it easy to plan your assignments and see them». | Явное самовыражение автора, не распространённость. / Explicit self-description, not prevalence. |
| My Study Life, 2026-11-27 | 1 | Жалоба: сначала нужно завести предметы, и это неочевидно («you have to put in subjects first. And this isn’t clear»). / Complaint that subjects must be created first and the flow is unclear. | Отрицательный отзыв после обновления; возможен эффект новизны. / Negative post-update review; possible novelty effect. |

**Вывод-гипотеза / Hypothesis:** понятный список сроков и важного на сегодня/неделю остаётся разумным первым сценарием, но порядок ввода «сначала предметы» может быть барьером. Нужно проверить сценарий добавления на новичках. / A clear deadline and today/this-week view remains a plausible first workflow, but requiring subjects first may create friction. Test the add flow with novices.

### 2. Простота настройки и когнитивная нагрузка / Setup simplicity and cognitive load

В выборке одновременно есть похвала за простоту и жалобы на перегруженность или запутанную настройку. / The sample contains both praise for simplicity and complaints about clutter or confusing setup.

| Приложение и дата / App and date | Оценка / Rating | Наблюдение (кратко) / Observation (short) | Ограничение / Limit |
| --- | --- | --- | --- |
| School Assistant, 2026-12-08 | 5 | «super easy to set up and use». | Хвалебный отзыв; не объясняет, что именно было простым. / Positive review; does not specify what felt easy. |
| Notion, 2026-12-10 | 4 | «every time I want to do something new small, it takes ages to figure out». | Опытный пользователь; не репрезентативно для новичков. / Experienced user; not representative of novices. |
| TickTick, 2026-12-05 | 5 | «at first it did overwhelm me a bit with all the different layout views & features». | Автор всё равно ставит 5 звёзд; речь о первых впечатлениях. / Still a 5-star review; about first impressions. |
| Tiimo, 2026-12-15 | 4 | «could be more intuitive, fewer layers»; автор считает, что приложение может оказаться чрезмерным для подростка независимо от технической подкованности. / Reviewer says it could be more intuitive with fewer layers and may be too much for a teen depending on temperament. | Единичное мнение взрослого о подростке, не данные о подростках. / One adult’s view about a teen, not teen data. |
| My Study Life, 2026-08-18 | 1 | Создание событий-занятий с временем, днями и семестрами названо «extremely complicated». | Негативный отзыв; техническая причина может быть ошибкой. / Negative review; may reflect a bug. |

**Вывод-гипотеза / Hypothesis:** новичку нужен короткий первый экран с одним очевидным действием; расширенные параметры стоит прятать до запроса. Это гипотеза для теста, а не установленный факт. / Novices likely need a short first screen with one obvious action; advanced options should stay out of the way until requested. This is a hypothesis to test, not an established fact.

### 3. Доступность и нейроотличность / Accessibility and neurodivergence

Часть авторов прямо называют СДВГ/аутизм и связывают с этим выбор инструмента. Это важный сигнал для доступности, но не оценка доли пользователей. / Some reviewers explicitly mention ADHD/autism and link it to tool choice. This is a relevant accessibility signal, not an estimate of prevalence.

| Приложение и дата / App and date | Оценка / Rating | Наблюдение (кратко) / Observation (short) |
| --- | --- | --- |
| Structured, 2026-12-11 | 5 | «As someone with ADHD - structured is the only to do list I have used consistently for years». |
| Structured, 2026-12-10 | 4 | «As a visual learner with ADHD, this app is a life saver»; просит поиск по задачам. / Asks for task search. |
| School Assistant, 2026-11-25 | 5 | Первый семестр в колледже; автор с СДВГ отмечает, что не забывает сдавать задания. / First college semester; reviewer with ADHD says they no longer forget submissions. |
| Tiimo, 2026-12-11 | 5 | «I have AuDHD… Tiimo was easy for me to learn». |
| Tiimo, 2026-12-02 | 1 | ИИ-функция удаляла и путала элементы; автору с СДВГ это не помогло («Making my ADHD worse, not better»). / AI feature confused tasks; reviewer with ADHD found it unhelpful. |
| Google Calendar, 2026-11-05 | 4 | Кнопка отмены перекрывает кнопку выполнения; «Drives my adhd brain crazy». / Undo button overlaps complete button; reviewer with ADHD finds it frustrating. |
| Notion, 2026-11-03 | 1 | Автор сообщает, что на старом iPad приложение зацикливается на экране входа после требования обновить iOS. / Reviewer reports an old iPad stuck in sign-in after an upgrade prompt. |

**Вывод-гипотеза / Hypothesis:** предсказуемые элементы управления, отсутствие перекрывающихся кнопок, поиск и понятные ошибки важны для доступности; ИИ и лишние слои интерфейса могут мешать, если работают нестабильно. Требуется проверка с пользователями и VoiceOver/Reduce Motion, а не только отзывы. / Predictable controls, no overlapping buttons, search, and clear errors matter for accessibility; AI and extra layers can get in the way when unreliable. Verify with users and VoiceOver/Reduce Motion, not reviews alone.

### 4. «Всё в одном» против отдельных приложений / All-in-one vs separate apps

В отзывах есть запрос на объединение (календарь, задачи, обзор дня в одном месте) и одновременно жалобы на сложность и перегруженность. / Reviews show demand for consolidation (calendar, tasks, day overview in one place) alongside complaints about complexity and clutter.

- **За объединение / For consolidation:** Structured, 2026-11-12, ★5: «The best all-in-one organizer… integrate with your existing calendar… organize your whole life in one app». / Structured, 2026-11-12, ★5 calls it the best all-in-one organizer.
- **Против перегруженности / Against overload:** TickTick, 2026-12-05, ★5: обзор говорит о перегруженности видами и функциями на старте; Notion, 2026-12-10, ★4: мелкие новые действия требуют времени на освоение. / TickTick’s reviewer felt overwhelmed by views/features at first; Notion’s reviewer says small new actions take ages to figure out.
- **Один сценарий, а не набор / One workflow, not a bundle:** School Assistant и Power Planner хвалят за ясные задания и сроки без описания сложной экосистемы; это не доказывает, что отдельные приложения лучше, но подтверждает ценность сфокусированного сценария. / School Assistant and Power Planner reviews praise clear assignments and deadlines rather than a complex ecosystem; this does not prove focused apps are better, but supports testing one focused workflow.

**Вывод-гипотеза / Hypothesis:** «всё в одном» не является универсальным предпочтением. Модульный подход Spog разумен, если базовый сценарий работает без настройки и включения лишних модулей; это нужно проверять на пользователях. / “All-in-one” is not a universal preference. Spog’s modular approach is plausible if the base workflow works without configuration or extra modules; validate with users.

### 5. Возраст, пол и менее технические пользователи / Age, gender, and less technical users

- В публичных отзывах **нет достоверных полей** о возрасте, поле или технической подготовке; авторы редко называют себя явно. / Public reviews have **no reliable fields** for age, gender, or technical background; reviewers rarely self-identify.
- Отдельные явные сигналы: Tiimo, 2026-10-28, ★4 — «perimenopausal working mom with ADHD»; Structured, 2026-11-03, ★5 — переход от роли stay-at-home mom к работе; Tiimo, 2026-12-15, ★4 — мнение о подростке; Notion, 2026-11-03, ★1 — жалоба на старый iPad. Это единичные голоса, а не доказательство предпочтений женщин, пожилых людей или подростков. / Individual explicit signals include one perimenopausal working mother with ADHD (Tiimo, 2026-10-28), one mother returning to work (Structured, 2026-11-03), one adult’s comment about a teen (Tiimo, 2026-12-15), and one old-iPad complaint (Notion, 2026-11-03). These are single voices, not evidence about women, older adults, or teens as groups.
- Мы **не** определяли пол или возраст по именам/аватарам и не делали выводов о «женской» или «возрастной» аудитории. Для этого нужны отдельные исследования с согласием участников. / We did **not** infer gender or age from names/avatars and make no claims about “female” or “older” preferences. That requires separate consent-based research.
- Менее технические пользователи в выборке прямо почти не представлены; жалобы на сложность (Notion, My Study Life, Tiimo) — косвенные сигналы, а не данные о новичках. / Less technical users are barely represented explicitly; complexity complaints (Notion, My Study Life, Tiimo) are indirect signals, not data about novices.

## Ограничения / Limitations

- Только US App Store и 11 приложений с отзывами; Google Play, Windows/Linux, Mac App Store и другие регионы не проверялись. / US App Store only, 11 apps with reviews; Google Play, Windows/Linux, Mac App Store, and other regions were not checked.
- До 3 страниц последних отзывов на приложение (100–150 записей); это не полная история и не случайная выборка. / Up to 3 pages of recent reviews per app (100–150 records); not a full history or random sample.
- Отзывы добровольные и часто эмоциональные; средние рейтинги смешивают все платформы и типы пользователей. / Reviews are voluntary and often emotional; aggregate ratings mix platforms and user types.
- Поиск в интернете был ограничен (бот-защита/ошибки), поэтому это исследование App Store, а не обзор всего рынка. / General web search was limited (bot checks/errors), so this is an App Store study, not a full market review.
- Нет данных о готовности платить и размере аудитории; единичные упоминания цены (Todoist, 2026-12-13, ★1 — жалоба на платный дедлайн; Power Planner, 2026-10-29, ★5 — похвала разовой покупке) не являются оценкой спроса. / No willingness-to-pay or market-size estimate; isolated price comments (Todoist, 2026-12-13, ★1 complaint about a paid deadline feature; Power Planner, 2026-10-29, ★5 praise for a one-time purchase) are not demand estimates.

## Рекомендации для проверки / Recommendations to validate

1. Держать один короткий сценарий: добавить предмет/задание, увидеть сроки и важное на 7 дней; не заставлять новичка создавать предметы заранее. / Keep one short workflow: add a course/task and see deadlines and the 7-day priority list; do not force novices to create subjects first.
2. Проверить добавление на 5–8 новичках и студентах с согласием; не связываться с людьми от имени владельца. / Test the add flow with 5–8 consenting novices and students; do not contact people on the owner’s behalf.
3. Добавить проверку VoiceOver/клавиатуры, Reduce Motion и понятные ошибки; анимации должны быть короткими и отключаемыми. / Check VoiceOver/keyboard, Reduce Motion, and clear errors; animations should be short and disableable.
4. Не обещать «всё в одном» как доказанное преимущество; проверять, какие модули реально нужны и не мешают базовому сценарию. / Do not promise “all-in-one” as proven; test which modules are genuinely needed and do not impede the base workflow.

## Статус задачи / Task status

Задача 4 в `TASKS.md` — **частично выполнено**: собраны проверяемые публичные отзывы и агрегированные рейтинги App Store с датами и ограничениями; не хватает репрезентативных данных о менее технических пользователях, разных возрастах/женщинах и других платформах, а также согласованных интервью. / Task 4 in `TASKS.md` is **partially completed**: verifiable public App Store reviews and aggregate ratings with dates and limits are collected; representative data on less technical users, ages/gender, and other platforms plus consent-based interviews are still missing.
