# Очередь задач / Agent task queue

Владелец хочет простое приложение для студентов и людей, которым не хочется разбираться в технике: сначала Mac, затем — если проверка и ресурсы позволят — Windows, Linux, Android, iOS и iPadOS. Начинай с PROJECT_LOG.md, затем читай FEATURE_ROADMAP.md, SECURITY.md и AGENTS.md. Один запуск — один ограниченный результат. Не заявляй о реализованных функциях без кода и проверок.

The owner wants an approachable app for students and less technical users: Mac first, then possibly Windows, Linux, Android, iOS, and iPadOS if validated and feasible. Start with the project diary, roadmap, security plan, and agent rules. One bounded deliverable per run; never claim a feature exists without code and checks.

## 1. Первый сценарий: планер учебного семестра / First workflow: student semester planner

**Статус / Status: Исследование записано; прототип заблокирован без macOS/Xcode runner / research recorded; prototype blocked pending a macOS/Xcode runner**

Проверь, что облачная среда может читать и писать именно Koika19/spog-mac. Сначала исследуй актуальные студенческие планеры и реальные отзывы студентов о том, как они ведут предметы, экзамены, зачёты и дедлайны; укажи источники, дату и ограничения. Не выдумывай интервью и не связывайся с пользователями от имени владельца. Сверь доступную сборку Swift/macOS, Intel и Apple Silicon, старые версии ОС и предложи обоснованный минимум macOS.

Если среда может собрать и проверить приложение, подготовь минимальный оригинальный прототип одной понятной функции планера: текущий семестр с предметами, отдельными экзаменами/зачётами/курсовыми, сроком и статусом, плюс короткий список важного на сегодня/неделю. Держи добавление простым для новичка, работай локально и не добавляй фоновых служб/сетевых запросов. Не делай полный календарь, редакторы, другие платформы или весь набор функций. Если сборка/доступ невозможны — запиши точный блокер. Попроси независимое ревью; черновой PR открывай только при подтверждённой записи и прохождении проверок. Не мержить. Обнови TASKS.md и PROJECT_LOG.md фактическими результатами.

Research current student planners and real student feedback about courses, exams, tests, and deadlines. Include source, date, and limits. Do not invent interviews or contact users on the owner's behalf. Check available Swift/macOS build, Intel/Apple Silicon, older OS, and recommend a justified minimum macOS.

If the environment can build and validate the app, make a minimal original prototype of one clear planner feature: current semester with courses, separate exams/tests/coursework, deadlines and status, plus a short today/this-week priority list. Keep adding items simple for novices; local-first, no background services or network requests. Do not build a full calendar, editors, other platforms, or all modules. Record the exact blocker if access/build is unavailable. Request independent review; open a draft PR only after verified write access and checks; never merge. Update TASKS.md and PROJECT_LOG.md with observed results.

**Готово, когда / Done when:** один сценарий проверен; показан реальный build/test результат или точный блокер, независимое ревью, список неподтверждённых систем; PR черновой при успехе.

### Результат проверки 2026-12-15 / 2026-12-15 checkpoint

- Черновой PR с результатами: [#3](https://github.com/Koika19/spog-mac/pull/3), не слит.
- Проверены четыре карточки студенческих планеров и выборка публичных отзывов; наблюдения, даты и ограничения записаны в [MARKET_RESEARCH.md](MARKET_RESEARCH.md).
- Доступ на запись подтверждён созданием отдельной ветки. Выбранная облачная среда — Linux x86_64 без Swift и Xcode; проект пока не содержит исходников или Xcode-проекта.
- Прототип, build/test на macOS, минимальная версия системы и Intel/Apple Silicon остаются непроверенными. Интервью/тест студентов не проводились. Follow-up Stage Manager остаётся в backlog. Нужен macOS/Xcode runner до выбора deployment target и заявления совместимости.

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
