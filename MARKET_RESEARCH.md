# Рынок и пользовательские сигналы / Market and user signals

**Срез / Snapshot: 2026-12-15.** Только публичные данные. Это первичное исследование, а не оценка рынка или готовности платить.

**Snapshot: 2026-12-15.** Public evidence only. This is initial research, not a market-size or willingness-to-pay estimate.


## Целевая аудитория и «одно приложение» / Audience and one-app hypothesis

**Позиция владельца / Owner's direction:** Spog должен быть особенно понятен студентам и людям, которые не хотят разбираться в технике и предпочитают одно приложение для базовых ежедневных задач. Владелец также попросил рассмотреть приложения для Windows, Linux, Android, iOS и iPadOS после проверки Mac-версии; это будущая гипотеза, не существующий охват.

**Owner's direction:** Spog should be especially approachable for students and people who do not want technical setup and would prefer one app for basic everyday tasks. The owner also wants to explore Windows, Linux, Android, iOS, and iPadOS after the Mac version is validated; this is a future hypothesis, not current platform coverage.

Это описание желаемого пользователя от владельца, а не независимое доказательство массового спроса. В этом первичном просмотре пока нет надёжной выборки с подтверждёнными студентами или начинающими пользователями, позволяющей сказать, чего им всем не хватает. Публичные жалобы на перегруженность приложениями и желание «всё в одном» нужно проверять отдельно на разных аудиториях; единственный пост или отзыв не является достаточным основанием.

This is the owner's intended user profile, not independent evidence of broad demand. This initial review has not yet found a reliable sample of verified students or novice users from which to claim what they all need. Public complaints about app overload or requests for an all-in-one tool must be validated across user groups; one post or review is not enough.

**Следующая проверка / Next validation:** сравнить 5–8 Mac-наборов утилит и узких приложений; собрать публичные отзывы/запросы о простоте установки и обучения; подготовить короткое интервью для студентов и менее технических пользователей. Не связываться с ними от имени владельца. Отдельно проверить женщин, пользователей с разным возрастом и доступностью, но не приписывать предпочтения по полу или аватару; личные пожелания владельца — отдельный сигнал.

Compare 5–8 Mac utility suites and focused apps; collect public feedback about setup and learning effort; prepare short interviews for students and less technical users. Do not contact people on the owner's behalf. Include women, users of different ages, and accessibility needs in future research without inferring preferences from gender or avatars; keep the owner's personal preferences as a separate signal.

## Технический запрос: сторона Stage Manager / Stage Manager side request

Владелец уточнил, что под «Постановщиком» имеется в виду macOS Stage Manager, а именно лента недавних приложений, которую он хочет перемещать влево/вправо.

- [Apple Support: Organize your Mac desktop with Stage Manager](https://support.apple.com/en-ie/guide/mac-help/mchl534ba392/27/mac/27), проверено 2026-12-15: описывает недавно использованные приложения слева, настройки видимости, desktop items и показа окон. Отдельная настройка стороны в данном руководстве не перечислена.
- [Mac Field Guide: Stage Manager settings and fixes](https://macfieldguide.com/spaces/stage-manager-not-working/), проверено 2026-12-15: утверждает, что Stage Manager перемещается вправо, если Dock расположен слева. Это стороннее руководство, не документация Apple; реальное поведение и поддерживаемые версии нужно проверить на Mac.

Вывод пока ограниченный: может быть доступен обходной путь через расположение Dock, но он меняет ещё и Dock. Нельзя описывать его как независимую настройку Stage Manager. Перед прототипом нужно проверить на целевой ОС и показать побочный эффект.

The owner clarified that “Stage Manager” means macOS Stage Manager's recent-app strip, which they want to move left/right. Apple's guide documents the strip on the left and settings for visibility, desktop items, and window behavior; it does not list a separate side control. A current third-party guide says Stage Manager shifts right when the Dock is placed on the left; this is not Apple documentation and needs real-Mac verification. The workaround changes the Dock too, so it must not be presented as an independent Stage Manager control.

## Наблюдаемые запросы / Observed requests

| Источник и дата | Что сообщил пользователь | Что это доказывает и чего не доказывает |
| --- | --- | --- |
| [Maccy #239 — Paste/delete multiple items](https://github.com/p0deje/Maccy/issues/239), открыт в 2021; на странице 38 реакций 👍 | Автор просит выбирать несколько записей истории и вставлять их вместе; в комментариях приводятся разрозненные поля формы и набор слов из документа. | Есть пользовательский запрос к конкретной функции. Это не доказывает спрос на целое приложение; issue старый, а реакция не равна числу покупателей. |
| [Maccy #1408 — группировка истории по вкладкам](https://github.com/p0deje/Maccy/issues/1408), открыт 2026-05-29, статус Open на дату просмотра | Автор описывает плоский список как неудобный для разных контекстов: рабочий код, личные заметки и временные ссылки; просит группы/вкладки. | Есть описанная проблема организации истории. По одному issue нельзя оценить распространённость. |
| [Maccy #1637 — не удалять защищённые записи](https://github.com/p0deje/Maccy/issues/1637), открыт 2026-11-12 | Запрос защищать отдельные элементы от автоматической очистки и обычного удаления истории. | Возможный сценарий сохранности данных. Частоту и важность для пользователей ещё нужно проверить. |
| [Maccy #1650 — shortcut для редактирования](https://github.com/p0deje/Maccy/issues/1650), открыт 2026-11-24 | Запрос быстрее редактировать выбранные элементы буфера. | Пример неудобства в конкретном процессе; не доказывает спрос на Spog. |

## Конкурентная среда / Competitive landscape

Категория уже насыщена. На дату исследования, например:

- [Raycast for Mac](https://github.com/raycast-software/raycast-for-mac) объединяет поиск, историю буфера, управление окнами, quick links и расширения.
- [menew](https://github.com/Quost/menew) и [OmniMac](https://github.com/BySergiMM/OmniMac) заявляют большие наборы нативных утилит в одном приложении.
- [DeskUtils](https://deskutils.app/changelog/) предлагает модульные инструменты меню-строки, включая менеджер буфера, цветовую палитру и предотвращение сна.
- Специализированные продукты вроде [Maccy](https://github.com/p0deje/Maccy) конкурируют простотой и глубиной одной функции.

Похожие наборы функций уже доступны. Поэтому «много утилит в одном приложении», «нативный Swift», «приватность» или «перевод на русский» по отдельности не являются доказанным отличием.

The category is crowded. Existing products already bundle launchers, clipboard, window controls, and menu-bar tools. A long utility list, native implementation, privacy, or Russian translation alone is not a validated differentiator.

## Что пока неизвестно / What remains unknown

- Сколько Mac-пользователей регулярно сталкиваются с одной и той же проблемой.
- Какой сценарий вызывает достаточно сильное недовольство, чтобы установить ещё одно приложение.
- Предпочитают ли пользователи единый набор модулей или более узкий инструмент.
- Какова готовность платить и какая недорогая модель подходит разным регионам.
- Насколько подпись/notarization, версия macOS, языки и способы оплаты ограничивают глобальное распространение.

We do not yet know the size of the affected audience, the strongest unmet workflow, whether users prefer a suite or a focused tool, acceptable pricing, or distribution limits across countries.

## Рекомендация / Recommendation

Не начинать с копии существующего набора функций. Мониторить свежие запросы в нескольких категориях, группировать их по частоте и серьёзности, а затем провести проверку с Mac-пользователями из нескольких регионов. Разрабатывать только один сценарий, подтверждённый как повторяющаяся проблема; цену проверять отдельно.

Do not start by copying an existing feature bundle. Monitor recent requests across several categories, group them by frequency and severity, then validate with Mac users in multiple regions. Build only one workflow confirmed as a recurring problem; validate price separately.

## Студенческие планеры: конкуренты и публичные отзывы / Student planners: competitors and public reviews

**Срез / Snapshot: 2026-12-15.** Проверены публичные карточки Apple App Store США и показанные на них отзывы. Числа рейтингов ниже — моментальный ответ Apple Lookup API на эту дату; они меняются и не являются размером рынка или готовностью платить.

**Snapshot: 2026-12-15.** Reviewed public US Apple App Store listings and the user reviews displayed on those pages. Rating counts are a point-in-time Apple Lookup API response; they change and do not measure market size or willingness to pay.

### Конкуренты / Competitors

| Продукт и источник / Product and source | Что заявлено в карточке / Listed workflow | Рейтинг в снимке / Snapshot rating |
| --- | --- | --- |
| [MyStudyLife](https://apps.apple.com/us/app/my-study-life-school-planner/id910639339) | Расписание и предметы, домашние задания, экзамены, оценки, напоминания; приложение заявляет синхронизацию между устройствами. | 4.49/5; 6,246 оценок. |
| [Power Planner](https://apps.apple.com/us/app/power-planner-homework-more/id1278178608) | Семестры, расписание и аудитории, задания и экзамены, напоминания, калькулятор оценок; заявлены синхронизация и работа на разных устройствах. | 4.82/5; 1,746 оценок. |
| [myHomework Student Planner](https://apps.apple.com/us/app/myhomework-student-planner/id303490844) | Карточка заявляет простой планер, который выполняет роль планера без сетевого подключения, и аккаунт с бесплатным доступом. | 4.53/5; 4,314 оценок. |
| [School Assistant](https://apps.apple.com/us/app/school-assistant-planner/id1465687472) | Задания и тесты, расписание и сведения о занятиях; разработчик заявляет отсутствие подписки, платных функций и рекламы. | 4.77/5; 4,840 оценок. |

Карточки уже покрывают большую часть намеченного сценария; одного списка предметов, дедлайнов и «сегодня» недостаточно, чтобы считать Spog отличимым. Эти карточки в основном относятся к мобильным продуктам; отдельное сравнение Mac-приложений и проверка их текущих функций не проводились.

The listings already cover much of the proposed workflow; a course list, deadlines, and a “today” view alone do not establish a differentiator. These listings are primarily mobile products; this pass did not compare Mac apps or verify their current feature sets independently.

### Выборка отзывов / Selected user reviews

Это примеры опубликованных отзывов на карточках App Store, выбранные по релевантности сценарию, а не случайная или репрезентативная выборка.

These are publicly posted App Store review examples selected for workflow relevance, not a random or representative sample.

| Дата, продукт, оценка / Date, product, rating | Наблюдаемый сигнал / Observed signal |
| --- | --- |
| 2024-08-20, [MyStudyLife](https://apps.apple.com/us/app/my-study-life-school-planner/id910639339?see-all=reviews), 2/5, “Downhill plummet” | Студент описал трудности с вводом сроков из syllabus: прокрутка к дате, смешение занятий и домашних заданий, непонятный порядок добавления (class → exam → task). Это конкретный сигнал о быстром вводе и различении типов, но относится к обновлению именно MyStudyLife. |
| 2025-08-17, [MyStudyLife](https://apps.apple.com/us/app/my-study-life-school-planner/id910639339?see-all=reviews), 2/5, “Sometimes older is better” | Отзыв упоминает исправление импорта, более трудное редактирование и ограничения календарного обзора. Это отзыв одного пользователя о конкретной версии, не доказательство общей проблемы всех планеров. |
| 2021-09-21, [MyStudyLife](https://apps.apple.com/us/app/my-study-life-school-planner/id910639339?see-all=reviews), 5/5, “Helped me so much!” | Пользователь ценил напоминания о сроках и отдельные представления заданий и календаря, но написал, что несколько дней разбирался с приложением. |
| 2026-11-11, [Power Planner](https://apps.apple.com/us/app/power-planner-homework-more/id1278178608?see-all=reviews), 5/5, “Great app and Great Customer Service!” | Студентке важны сроки, оценки и расписание; в отзыве также названы нехватка гибких настроек времени занятий и лабораторных. |
| 2021-05-16, [School Assistant](https://apps.apple.com/us/app/school-assistant-planner/id1465687472?see-all=reviews), 4/5, “Excellent App, But Missing Some Features From Competitors” | Пользователь отметил раздельный ввод расписания и предметов, отсутствие календарного обзора сроков и списка завершённых заданий. |

### Вывод и ограничения / Finding and limits

**Факты:** существующие карточки предлагают семестры/занятия, задания или экзамены, напоминания и календарные представления; доступность офлайн различается по продуктам.

**Публичные пользовательские сигналы:** в выбранных отзывах встречаются забытые дедлайны, быстрый ввод данных из syllabus, различение занятия и задания, предсказуемое редактирование, гибкое расписание и контроль завершённых дел.

**Гипотеза Spog:** новичку может помочь простой локальный поток «предмет → экзамен/зачёт/курсовая → срок и статус → что важно сегодня/на неделе», без большого календаря и лишних обязательных полей. Ни спрос именно на Mac, ни превосходство такого потока пока не подтверждены.

**Ограничения:** отзывы относятся к разным годам, приложениям и версиям; это самоотбор пользователей, а карточка может показывать только часть отзывов. Не проводились интервью, опрос, наблюдение за выполнением задачи или сравнение на Mac. Следующий исследовательский шаг — проверить добавление предмета и дедлайна с несколькими студентами; не представлять выборку отзывов как доказательство спроса.

**Facts:** listings include semesters/classes, assignments or exams, reminders, and calendar views; offline availability differs by product.

**Public user signals:** the selected reviews mention missed deadlines, entering syllabus items quickly, distinguishing classes from assignments, predictable editing, flexible schedules, and seeing completed work.

**Spog hypothesis:** beginners may benefit from a simple local flow—course → exam/test/coursework → due date and status → what matters today/this week—without a large calendar or unnecessary required fields. Mac-specific demand and superiority are not established.

**Limits:** reviews span different years, products, and versions; they are self-selected, and a listing may display only part of its reviews. No interviews, survey, task observation, or Mac comparison was conducted. The next research step is to test adding a course and deadline with several students; do not present this review sample as demand proof.

## Sources / Источники

Ссылки проверены 2026-12-15. Данные могут измениться; перед решением обнови исследование.

Links were checked on 2026-12-15. Data may change; refresh this research before making a decision.
