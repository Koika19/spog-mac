# Сторона ленты Stage Manager — заметка о выполнимости / Stage Manager strip side — feasibility note

**Дата / Date:** 2026-12-19
**Статус / Status:** требует проверки на целевом Mac до реализации; системные настройки в этом запуске не менялись. / needs verification on the target Mac before implementation; no system settings were changed in this run.

## Что уже известно из проверенных источников проекта / What is already known from checked project sources

- Руководство Apple [Organize your Mac desktop with Stage Manager](https://support.apple.com/en-ie/guide/mac-help/mchl534ba392/27/mac/27) описывает ленту недавних приложений слева и перечисляет настройки видимости и окон; отдельного переключателя стороны ленты в проверенном руководстве нет. Источник и дата проверки (2026-12-15) записаны в [MARKET_RESEARCH.md](../MARKET_RESEARCH.md). / Apple's guide describes the recent-apps strip on the left and lists visibility/window settings; the checked guide has no separate strip-side control. Source and check date (2026-12-15) are recorded in MARKET_RESEARCH.md.
- Стороннее руководство [Mac Field Guide: Stage Manager settings and fixes](https://macfieldguide.com/spaces/stage-manager-not-working/) сообщает, что лента Stage Manager переходит вправо, если Dock расположен слева. Это не документация Apple; поведение нужно проверить на реальном Mac. Источник и дата проверки (2026-12-15) также записаны в MARKET_RESEARCH.md. / The third-party Mac Field Guide reportedly says the Stage Manager strip moves to the right when the Dock is on the left. This is not Apple documentation and still requires real-Mac verification; the source and check date (2026-12-15) are recorded in MARKET_RESEARCH.md.
- **Не проверено в этом автоматическом запуске:** агент работал только с файлами репозитория и не выполнял ручную проверку интерфейса macOS и не менял Dock или Stage Manager. / **Not verified in this automated run:** the agent only read and wrote repository files; it did not perform a manual macOS UI check or change Dock/Stage Manager settings.

## Выполнимость / Feasibility

- В проверенном руководстве Apple нет отдельной документированной настройки стороны ленты Stage Manager. / The checked Apple guide documents no dedicated setting for the Stage Manager strip side.
- Единственный известный обходной путь — поставить Dock слева; это меняет и сам Dock, то есть является побочным эффектом, а не независимой настройкой Stage Manager. / The only known workaround is placing the Dock on the left; this also moves the Dock itself, so it is a side effect rather than an independent Stage Manager option.
- Обратимость: возврат Dock на прежнее место должен вернуть прежнюю раскладку, но это нужно подтвердить на целевом Mac. / Reversibility: restoring the Dock position should restore the previous layout, but this must be confirmed on the target Mac.

## Рекомендация / Recommendation

До реализации проверить поведение на целевых версиях macOS и поддерживаемом железе, получить явное подтверждение владельца на обратимую смену положения Dock и ясно показать побочный эффект. Не менять системные настройки скрытно или автоматически. / Before implementing anything, verify the behavior on the target macOS versions and supported hardware, obtain explicit owner confirmation for a reversible Dock position change, and clearly disclose the side effect. Do not change system settings silently or automatically.
