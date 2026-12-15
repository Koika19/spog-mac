# Spog Mac — product brief / описание продукта

## Цель / Vision

Сделать **Spog Mac** максимально удобным приложением-утилитой для пользователей по всему миру: быстрым в освоении, надёжным в ежедневной работе, приватным и доступным по цене. В перспективе другие приложения семейства будут иметь собственные названия **Spog + отличающее слово**.

Build **Spog Mac** as an exceptionally convenient utility app for people worldwide: quick to learn, reliable every day, privacy-conscious, and affordable. Future apps in the family will use **Spog + a distinct qualifier**.

Это амбиция, а не подтверждённое преимущество или обещание коммерческого успеха. Продукт ещё не выбран: сначала нужно найти и подтвердить проблему.

This is an ambition, not a validated advantage or guarantee of commercial success. The product direction is not selected yet; first identify and validate a problem.

## Пользователь / Audience

Основной задуманный пользователь — студент или человек, который не хочет разбираться в технике и собирать по отдельности множество программ для обычных задач. Spog должен вести человека простыми шагами: открыть нужный инструмент, сделать дело и закрыть его без сложной настройки. Это выбранный владельцем целевой образ, но его распространённость и неудовлетворённость нынешними решениями ещё нужно проверить. Исследуй Mac-пользователей по миру, включая СНГ; отдельно изучай студентов, начинающих пользователей и разные рабочие привычки, не делая выводов о целых группах по единичным сообщениям.

The intended primary user is a student or someone who does not want to learn technical details or assemble many separate apps for everyday tasks. Spog should guide the person through simple steps: open the right tool, get the task done, and move on without complex setup. This is the owner's chosen audience direction, not yet validated demand. Research Mac users worldwide, including CIS users; study students, less technical users, and different work styles without generalizing from isolated posts.

## Рабочие гипотезы / Working hypotheses

Каждая гипотеза требует проверки и может быть отвергнута:

1. Пользователям неудобно собирать несколько фрагментов из буфера обмена в один результат; они хотят выбрать несколько записей и вставить их в заданном порядке.
2. Длинную историю буфера трудно организовать без групп, контекстов, закрепления и быстрого поиска.
3. Людям нужны отдельные повседневные функции в одном месте, но нынешние «всё-в-одном» приложения могут стать слишком сложными.
4. Локализация, лёгкая установка и понятные права доступа могут быть важнее ещё одного редкого модуля.
5. Доступная модель покупки может убрать барьер, но готовность платить и приемлемую цену нужно проверить по регионам.

1. Users may struggle to assemble several clipboard fragments and want to select multiple entries and paste them in order.
2. Long clipboard histories may be hard to manage without groups, contexts, pins, and fast search.
3. People may want everyday utilities in one place, while existing all-in-one apps may feel too complex.
4. Localization, easy installation, and clear permission requests may matter more than another rarely used module.
5. Affordable pricing may reduce friction, but willingness to pay and an acceptable price must be validated by region.

## Выбор направления / Choosing a wedge

Не объединяй гипотезы в MVP автоматически. Выбери одну аудиторию и одну повторяющуюся задачу, где данные показывают неудовлетворённость нынешними решениями. Затем собери короткий прототип сценария и проверь его с пользователями.

Do not combine all hypotheses into an MVP automatically. Select one audience and one recurring task where evidence shows current solutions are unsatisfactory. Then make a small scenario prototype and validate it with users.

## Коммерческие критерии / Commercial criteria

До разработки полноценного приложения исследуй частоту проблемы, бесплатные и платные альтернативы, поддерживаемые версии macOS и реальные способы установки и оплаты по регионам. Проверь, предпочитают ли люди недорогую разовую покупку, бесплатное ядро с оплатой за нужный набор или другую модель. Учти стоимость подписи, нотариализации, обновлений, локализации и поддержки.

Before building a full app, research problem frequency, free and paid alternatives, supported macOS versions, and actual install and payment options by region. Test whether users prefer a low one-time purchase, a free core with paid features, or another model. Account for signing, notarization, updates, localization, and support costs.

Не публикуй выдуманные TAM/SAM/SOM, цену, конверсию или прогноз выручки. Звёзды GitHub и единичные запросы — только отдельные сигналы.

Do not publish invented TAM/SAM/SOM, pricing, conversion, or revenue forecasts. GitHub stars and isolated requests are only individual signals.

## Защита и приватность / Privacy

Если выбранный сценарий затрагивает буфер обмена, экран, файлы или активное окно, заранее изучи чувствительность данных и технические ограничения macOS. Нужны понятные разрешения, обработка на устройстве по возможности, исключение секретов, видимая пауза и очистка данных.

If the chosen workflow touches clipboard, screen, files, or the active window, first assess data sensitivity and macOS constraints. Use clear permission prompts, on-device processing where possible, secret exclusions, a visible pause, and deletion controls.


## Запрошенные модули и языки / Requested modules and languages

Владелец рассматривает модульное приложение с гибким таймером фокуса, обычным таймером и напоминаниями о перерывах для отдыха глаз; режим Pomodoro может быть одним из настраиваемых пресетов. Нет основания утверждать, что один цикл научно лучший; не обещать улучшение зрения. Почасовым планером, календарём и Markdown-заметками; локальными рабочими звуками и DJ-плейлистами; мини-зеркальцем камеры по нажатию; утилитами мыши/Mission Control; опциональной локальной историей буфера; эквалайзером с пресетами по приложениям; и простым AI-помощником, работающим только по запросу. Можно отключать ненужные модули. Это очередь кандидатов, а не обязательный объём первого релиза; порядок и технические ограничения записаны в [FEATURE_ROADMAP.md](FEATURE_ROADMAP.md).

The owner is considering a modular app with a flexible focus timer, general countdown timer, and eye-rest break reminders; Pomodoro may be one configurable preset. Do not claim one cycle is scientifically best or promise vision improvement. The app may also include an hourly planner, calendar and Markdown notes; local work sounds and DJ playlists; an on-demand camera mirror; mouse/Mission Control utilities; optional local clipboard history; app-specific equalizer presets; and a simple on-demand AI helper. Unwanted modules should be disableable. This is a candidate list, not the scope of the first release; see the roadmap for order and technical constraints.

Сохранять русский и английский; целевые дополнительные локали: турецкий, армянский, французский, немецкий, португальский, испанский, японский, китайский и корейский. В roadmap записаны региональные варианты и следующая возможная волна локалей. Переводы выпускать по мере готовности и проверки носителями языка.

Keep Russian and English; requested additional locales are Turkish, Armenian, French, German, Portuguese, Spanish, Japanese, Chinese, and Korean. The roadmap specifies regional variants and a possible next wave. Ship translations only when reviewed by native speakers.

## Простота и единый набор / Simplicity and one app

Цель — помочь обычному пользователю обходиться меньшим числом программ для базовых дел: таймер, план дня, простая заметка, базовое действие с документом или медиа. Не перегружать новичка всем набором сразу: понятная стартовая страница, короткие объяснения, поиск, разумные значения по умолчанию и отключаемые модули. Продвинутые редакторы остаются отдельным исследованием и не должны утяжелить базовую установку.

The goal is to help everyday users use fewer apps for basic tasks: a timer, daily plan, simple note, or basic document/media action. Do not overwhelm beginners with every tool at once: use a clear home screen, short explanations, search, sensible defaults, and disableable modules. Advanced editors need separate research and must not bloat the basic install.

## Платформы и минимум системы / Platforms and OS baseline

Начать с Mac. Точную минимальную macOS ещё нужно выбрать по сборке и тестам; агенты должны проверить Intel и Apple Silicon и записать минимум для каждого модуля. В перспективе владелец хочет изучить Windows, Linux, Android, iOS и iPadOS. Телефонные и планшетные версии могут иметь отдельные короткие сценарии. Никакая из этих дополнительных платформ пока не реализована и не гарантирована.

Start with Mac. The minimum macOS must be selected through build and compatibility checks; agents must check Intel and Apple Silicon and document module-level limits. Longer term, the owner wants to investigate Windows, Linux, Android, iOS, and iPadOS. Phone and tablet editions may focus on shorter workflows. None of these additional platforms is implemented or guaranteed yet.

## Дополнительные идеи / Additional ideas

Владелец также запросил выбор стороны ленты Stage Manager, плавные короткие анимации, необязательный Liquid Glass, цитаты, фото/видео/PDF/Word/Excel-функции, а также эквалайзер. Это пожелания для изучения: проверять отдельно техническую возможность, лицензию, безопасность файлов, нагрузку и спрос. См. FEATURE_ROADMAP и SECURITY.

The owner also requested Stage Manager strip-side choice, short smooth animations, optional Liquid Glass, quote cards, photo/video/PDF/Word/Excel features, and an equalizer. These are candidates to study individually for feasibility, licensing, file safety, resource use, and demand. See FEATURE_ROADMAP and SECURITY.


## Главный кандидат для студентов / Primary student workflow candidate

Планер должен помогать студенту быстро понять, что происходит в текущем семестре: список предметов; отдельные экзамены и зачёты; курсовые, проекты и другие задания; сроки, важность и статус; простой обзор «сегодня» и «на этой неделе». Добавление предмета или срока должно быть коротким и объяснённым. Не превращать первый экран в сложную систему управления проектами. Сначала проверить этот сценарий со студентами; это пока продуктовый приоритет владельца, а не уже реализованный функционал.

The planner should help a student quickly understand the current semester: courses; exams and tests; coursework, projects, and assignments; deadlines, importance, and status; and a clear today/this-week view. Adding a course or deadline should be quick and guided. Do not turn the home screen into a complex project-management system. Validate this workflow with students first; it is the owner's product priority, not an implemented feature.

