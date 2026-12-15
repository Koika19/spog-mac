# Очередь задач / Agent task queue

Владелец хочет простое приложение для студентов и людей, которые не хотят разбираться в технике: сначала Mac, затем — если проверка и ресурсы позволят — Windows, Linux, Android, iOS и iPadOS. Начинай с PROJECT_LOG.md, затем читай FEATURE_ROADMAP.md, SECURITY.md и AGENTS.md. Один запуск — один ограниченный результат. Не заявляй о реализованных функциях без кода и проверок.

The owner wants an approachable app for students and less technical users: Mac first, then possibly Windows, Linux, Android, iOS, and iPadOS if validated and feasible. Start with the project diary, roadmap, security plan, and agent rules. One bounded deliverable per run; never claim a feature exists without code and checks.

## 1. Проверить настройку стороны Dock / Investigate Dock position choice

**Статус / Status: Research recorded — app prototype blocked in current cloud environment / исследование записано, прототип заблокирован текущей облачной средой**

Проверь доступ облака на чтение и запись именно в Koika19/spog-mac. Изучи документированные способы настройки Dock на поддерживаемых macOS: можно ли надёжно выбрать левую/нижнюю/правую сторону, что потребуется для применения, обратимо ли изменение, что делает рестарт Dock и есть ли более безопасный вариант. Не используй неподтверждённые команды и не перезапускай системный процесс скрытно. Отдельно выясни минимальную macOS и поведение на Intel/Apple Silicon. Если способ безопасен и документирован — сделай узкий прототип UI с понятным выбором стороны, описанием эффекта, отменой и проверкой; иначе опиши точный блокер и альтернативу. Обнови журнал и открой черновой PR только если запись и нужная среда проверены. Не делать другие модули в этом запуске.

Research documented ways to choose the Dock's left/bottom/right position on supported macOS. Check application steps, reversibility, Dock restart effects, and safer options. Do not rely on undocumented commands or silently restart a system process. Determine minimum macOS and Intel/Apple Silicon behavior. If a safe documented route exists, build a narrow UI prototype with a clear side selector, impact explanation, undo, and verification; otherwise record the blocker and alternative. Update the diary and open a draft PR only if write access and validation are confirmed. Do not build other modules in this run.

**Готово, когда / Done when:** есть подтверждённый источник/проба для способа, точный минимум ОС, проверенный diff/сборка при доступности, независимое ревью или явно записанный блокер. PR — черновой; автоматического слияния нет.



**Результат исследования / Research result (2026-12-15):**

- Доступ подтверждён: репозиторий виден через GitHub; метаданные GitHub показывают права записи администратора. Ветка `codex/dock-position-investigation-2026-12-15` создана для фиксации результата.
- Apple документирует ручной выбор стороны в «Системные настройки → Рабочий стол и Dock»: слева, снизу или справа. Возврат к прежней стороне доступен через тот же пункт настроек. Руководство Apple не предписывает перезапуск Dock.
- Публичная документация `NSDockTile` описывает содержимое плитки приложения в Dock, но не предоставляет документированную настройку глобального положения Dock. Поэтому автоматическое переключение из приложения не реализуется этим подтверждённым API. Безопасная альтернатива — показать шаги и открыть настройки только через документированный URL, если Apple документирует такой URL; в этой проверке такой URL не подтверждён.
- Apple не указывает в проверенных руководствах минимальную macOS. Поведение на Intel и Apple Silicon отдельно не проверено. Не заявлять минимум или архитектурную совместимость по предположению.
- Текущая облачная машина — Linux x86_64; `xcodebuild` и `swift` недоступны. Сборка и проверка Mac-приложения здесь невозможны. Узкий UI-прототип и PR с кодом не делались.

**Источники / Sources:** [Apple: Change Desktop & Dock settings](https://support.apple.com/guide/mac-help/change-dock-settings-mchlp1119/mac), [Apple: Use the Dock](https://support.apple.com/guide/mac-help/use-the-dock-on-mac-mh35859/mac), [Apple Developer: NSDockTile](https://developer.apple.com/documentation/appkit/nsdocktile).

**Блокер / Blocker:** для кода, сборки и проверки требуется macOS/Xcode runner, а автоматическое изменение положения Dock не подтверждено публичным AppKit API. Следующий безопасный шаг — только документальная подсказка к стандартной панели настроек, после появления проверяемой macOS-сборки.

## 2. Исследовать студентов и начинающих пользователей / Research students and novice users

**Статус / Status: Open**

Сравни базовые повседневные задачи студентов и людей, которым важна простота настройки. Сверь наборы всё-в-одном и отдельные приложения, реальные отзывы о перегруженности и желаемой простоте. Не выдумывай интервью и не связывайся с пользователями от имени владельца. Отдельно изучай женщин и потребности доступности, но не делай выводов по единичным сигналам или профилю автора.

Compare everyday student and less technical user tasks; review all-in-one suites and focused apps; record real feedback about setup complexity. Do not invent interviews or contact users on the owner's behalf. Include women and accessibility needs in research without generalizing from isolated signals or profile images.

**Готово, когда / Done when:** evidence table с источником, датой, сценарием и ограничениями выборки; один сценарий для проверки; список неизвестного.

## 3. Зафиксировать матрицу платформ / Establish platform support matrix

**Статус / Status: Open**

Для Mac установить обоснованный минимум macOS, версию Xcode/Swift и Intel/Apple Silicon на основании реальной сборки и проверок. Позже отдельно исследовать Windows, Linux, Android, iOS и iPadOS; телефонные/планшетные потоки должны учитывать маленькие экраны и отличаться от desktop UI. Не обещать поддержку без реального build/test.

For Mac, identify a justified minimum macOS, Xcode/Swift version, Intel and Apple Silicon based on actual builds and tests. Later investigate Windows, Linux, Android, iOS, and iPadOS separately; mobile/tablet workflows should fit small screens rather than copy desktop UI. Do not claim support without builds and tests.

**Готово, когда / Done when:** таблица поддерживаемых/планируемых систем с фактическими доказательствами, минимумом для каждого модуля и пробелами.

## 4. Первый основной сценарий и прототип / First core workflow and prototype

**Статус / Status: Open — после исследования / after research**

Выбрать один небольшой сценарий (кандидаты в roadmap: фокус/перерыв, простой планер/заметка, Dock-side helper) по публичным данным и простому пользовательскому пути. Сначала построить оригинальный минимальный нативный прототип. Не пытаться сразу сделать редакторы Word/Excel/Photoshop или видео. Следовать SECURITY.md, учитывать простоту для нетехнического пользователя и отключаемость модулей.

Choose one small workflow (roadmap candidates include focus/breaks, simple planner/notes, or a Dock-side helper) using public evidence and a clear user path. Build an original minimal native prototype first. Do not attempt Word/Excel/Photoshop or video editor equivalents in this task. Follow SECURITY.md, make the first-use path approachable, and keep modules disableable.

**Готово, когда / Done when:** один сценарий проходит от начала до результата; есть реальная сборка/проверки, ограничения, независимое ревью и запись в дневнике. Черновой PR только при подтверждённом доступе.

## Дальше / Later

- Основу локализации RU/EN, затем остальные языки волнами с проверкой носителями.
- Почасовой планер, заметки и цитаты.
- Фото/видео/PDF/Office — сначала ограниченные операции и проверка безопасности/лицензий; полноценные редакторы отдельно.
- Остальные платформы — после проверки Mac-сценария и переносимости.
- Полный порядок модулей и критерии: FEATURE_ROADMAP.md.
