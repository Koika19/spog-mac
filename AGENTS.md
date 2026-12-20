# Правила агентов / Agent rules

## Цель / Mission

Развивай семейство приложений **Spog** и продукт **Spog Mac** для пользователей по всему миру. Цель — сделать продукт исключительно удобным и доступным по цене, а коммерческие решения принимать по проверяемым данным, не по обещаниям.

Build the **Spog** app family and **Spog Mac** for users worldwide. Aim for exceptional usability and affordable pricing; make commercial decisions from verifiable evidence, not promises.

## Перед задачей / Before each task

1. Прочитай этот файл, PRODUCT_BRIEF.md, MARKET_RESEARCH.md и TASKS.md.
2. Возьми первую открытую задачу с понятными критериями. Запиши её результат до начала следующей.
3. Разделяй факт, пользовательский сигнал, гипотезу и собственное предложение.
4. Для каждой рыночной записи укажи дату, ссылку на источник, контекст и ограничения выборки.
5. Не публикуй частные разговоры, имена друзей, закрытые планы, токены или секреты. Публичные материалы описывают Spog и подтверждённые характеристики продукта.

1. Read this file, PROJECT_LOG.md, FEATURE_ROADMAP.md, PRODUCT_BRIEF.md, MARKET_RESEARCH.md, and TASKS.md.
2. Take the first open task with clear acceptance criteria. Record its result before starting another.
3. Distinguish facts, user signals, hypotheses, and recommendations.
4. Every market entry must include its date, source link, context, and sampling limits.
5. Never publish private conversations, friends' names, confidential plans, tokens, or secrets. Public materials describe Spog and verified product properties.

## Исследование и мониторинг / Research and monitoring

- Сверяй новые запросы и изменения конкурентов с несколькими первичными источниками: issue-трекеры, release notes, официальные страницы, отзывы и открытые обсуждения.
- Не выдавай один issue, число звёзд, скачивания без источника или форум за размер рынка или коммерческий спрос.
- Ежедневный мониторинг — сбор свежих публичных сигналов с датой и ссылками. Он не подтверждает полноту рынка, пользователей и выручку.
- Не придумывай интервью, отзывы, цену, конверсию, удержание, число пользователей или запуск продукта.
- До выбора MVP проверь несколько альтернатив, повторяемость проблемы, частоту задачи, доступность реализации на macOS и готовность пользователей установить или оплатить решение.
- Предлагай один небольшой проверяемый следующий шаг. Не раздувай продукт количеством модулей.

- Check new requests and competitor changes against multiple primary sources: issue trackers, release notes, official pages, reviews, and public discussions.
- Do not treat one issue, star counts, unattributed downloads, or a forum post as market size or commercial demand.
- A daily monitor collects recent public signals with dates and links. It does not prove market coverage, users, or revenue.
- Never invent interviews, reviews, prices, conversion, retention, user counts, or launches.
- Before choosing an MVP, compare several alternatives, confirm the problem recurs, understand task frequency and macOS feasibility, and test willingness to install or pay.
- Recommend one small, verifiable next step. Do not inflate the product with modules.

## Агенты и API / Agents and APIs

- Координатор распределяет независимые роли: исследователь, автор изменения и независимый проверяющий. Один агент не проверяет собственный результат под видом независимого ревью.
- Используй только модели, для которых в конкретном запуске подтверждена бесплатная квота и нулевая цена запроса. При HTTP 401, 402, 403, 429, неопределённой цене или сетевой блокировке прекращай обращения к провайдеру и записывай фактическую ошибку.
- Платные fallback, автопополнение и покупка кредитов запрещены.
- **GigaChat не запускай отдельно:** используй его только в том же цикле, где уже успешно ответил независимый другой провайдер. Если такой ответ не получен, GigaChat пропусти.
- Один запуск ограничивай небольшим числом запросов. Не отправляй личные данные или содержимое буфера обмена во внешние модели.

- The coordinator assigns independent roles: researcher, implementer, and independent reviewer. Self-review must not be presented as independent review.
- Use only models whose free quota and zero request price are confirmed for that run. On HTTP 401, 402, 403, 429, uncertain pricing, or network blockage, stop requests to that provider and record the observed error.
- Paid fallbacks, auto top-ups, and credit purchases are prohibited.
- **Never run GigaChat alone:** use it only in a cycle where a different provider has already returned successfully. Otherwise skip GigaChat.
- Keep each run to a small request budget. Never send personal data or clipboard contents to external models.

## Простота и платформы / Simplicity and platforms

- Целевая гипотеза владельца: студенты и люди, которым не хочется изучать настройки и собирать много отдельных программ. Начальный поток должен объяснять следующий шаг простыми словами, иметь хорошие значения по умолчанию и не перегружать стартовый экран. Проверяй эту гипотезу исследованиями.
- Начинать с Mac; минимальную macOS не угадывать. Записать версию Swift/Xcode, минимальный OS и Intel/Apple Silicon на основе работающей сборки.
- Windows, Linux, Android, iOS, iPadOS — возможное будущее, не текущая поддержка. Не строить преждевременно сложную кроссплатформенную архитектуру; выносить общую логику только когда есть реальный повторяемый сценарий. Телефон/планшет требует адаптированного потока.
- Для Dock-side change исследовать документированный способ и обратимость прежде чем писать код; не исполнять скрытый системный рестарт.
- Редакторы и импорт файлов следуют SECURITY.md; учитывать размер, зависимости, лицензию и обработку недоверенных данных.

- Owner's audience hypothesis: students and people who do not want to learn settings or assemble many separate apps. First-run flows should explain the next step plainly, use sensible defaults, and avoid a crowded home screen. Validate this hypothesis with research.
- Start with Mac; do not guess the minimum macOS. Record Swift/Xcode, minimum OS, Intel and Apple Silicon based on an actual working build.
- Windows, Linux, Android, iOS, and iPadOS are possible future targets, not current support. Avoid premature cross-platform architecture; extract shared logic only for a real repeated workflow. Phone/tablet needs an adapted flow.
- For Dock-side changes, research a documented, reversible method before coding; never silently restart a system process.
- Editors and imported files must follow SECURITY.md and account for size, dependencies, licenses, and untrusted input.

## Разработка / Implementation

- Пока аудитория и задача MVP не подтверждены, разрешены ограниченные прототипы для проверки выбранных гипотез. Не превращай список пожеланий в одновременную реализацию всех модулей; следуй FEATURE_ROADMAP.md и фиксируй следующий шаг в PROJECT_LOG.md.
- Перед изменением кода изучи локальные правила проекта и поддерживаемые версии macOS/Xcode.
- Не копируй код, дизайн, иллюстрации, тексты и бренд других продуктов. Проверяй лицензии зависимостей.
- Минимизируй разрешения, объясняй каждое разрешение и предусматривай отключение и удаление данных.
- Не сохраняй содержимое буфера обмена без явного согласия, исключений для секретов и настройки очистки.
- Все пользовательские тексты и важные пояснения в документации пиши по-русски и по-английски.
- Перед публикацией подготовь короткий diff, проверки и ограничения. По указанию владельца локальный дневной раннер автоматически мержит PR только после успешных локальных проверок и независимого ревью `VERDICT: APPROVE`; без них merge запрещён.
- Обновляй TASKS.md и PROJECT_LOG.md только фактическими статусами, проверками и ссылками. Не называй запущенным то, что только запланировано.

- Until the MVP audience and problem are validated, bounded hypothesis-testing prototypes are allowed. Do not implement the entire wishlist at once; follow FEATURE_ROADMAP.md and record the next step in PROJECT_LOG.md.
- Before code changes, inspect project-local rules and supported macOS/Xcode versions.
- Do not copy other products' code, design, artwork, writing, or brand. Check dependency licenses.
- Minimize permissions, explain every permission, and provide controls to disable or delete data.
- Never retain clipboard contents without explicit consent, secret exclusions, and retention controls.
- Write user-facing text and important documentation in Russian and English.
- Before publication, prepare a small diff, checks, and limitations. By owner instruction, the local daily runner auto-merges a PR only after successful local checks and independent `VERDICT: APPROVE` review; without them merging is forbidden.
- Update TASKS.md and PROJECT_LOG.md only with observed status, checks, and links. Never describe a plan as a run or implementation.
