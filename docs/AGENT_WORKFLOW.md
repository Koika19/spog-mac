# Роли агентов / Agent roles

Этот файл описывает ручной многомодельный цикл для Spog Mac. Запуск выполняет владелец из OpenCode; фоновых расписаний и автоматических запросов здесь нет.

This file describes the manual multi-model cycle for Spog Mac. The owner starts it from OpenCode; there are no background schedules or automatic requests here.

## Роли / Roles

| Роль / Role | Где / Where | Что делает / What it does |
| --- | --- | --- |
| Координатор / Coordinator | основной агент / primary agent | Выбирает один ограниченный шаг, распределяет роли, проверяет факты и итог. Не выдаёт план за результат. / Picks one bounded step, assigns roles, verifies facts and the result. Never presents a plan as a result. |
| Исследователь / Researcher | `.opencode/agents/researcher.md` | Только чтение. Отделяет факты, сигналы, гипотезы; даёт план и список файлов. / Read-only. Separates facts, signals, hypotheses; returns a plan and affected files. |
| Реализатор / Implementer | основной агент / primary agent | Меняет файлы в отдельной ветке `codex/...`, запускает сборку и тесты. / Edits files on a `codex/...` branch and runs build/tests. |
| Ревьюер / Reviewer | `.opencode/agents/reviewer.md` | Только чтение. Независимо проверяет diff, факты и формулировки; не ревьюит собственную работу. / Read-only. Independently checks the diff, facts, and wording; never reviews its own work. |

## Правила / Rules

- Один запуск — один небольшой результат. / One run, one small deliverable.
- Модели не редактируют одну ветку одновременно: реализатор пишет, ревьюер только читает. / Models never edit the same branch at once: the implementer writes, the reviewer only reads.
- Использовать только модели с подтверждённой нулевой ценой и доступной бесплатной квотой. / Use only models with a confirmed zero price and available free quota.
- При `Free usage limit reached`, HTTP 402/429 или неясной цене остановить обращения к этой модели и записать ошибку. Не переключаться на платный маршрут. / On `Free usage limit reached`, HTTP 402/429, or unclear pricing, stop calling that model and record the error. Never switch to a paid route.
- Не отправлять секреты, личные данные и содержимое буфера обмена во внешние модели. / Never send secrets, personal data, or clipboard contents to external models.
- Независимое ревью обязательно отмечать отдельно: какая модель и какой вердикт. / Record independent review explicitly: which model and which verdict.

## Проверенная доступность на 2026-12-16 / Verified availability, 2026-12-16

| Модель / Model | Статус / Status |
| --- | --- |
| `opencode/deepseek-v4.1-flash-free` | Работает: координация, реализация, проверки. / Works: coordination, implementation, checks. |
| `opencode/mimo-v2.6-flash-free` | Работает: независимое ревью. / Works: independent review. |
| `opencode/flint-v1.1-free` | `Free usage limit reached`. / Free usage limit reached. |
| `opencode/subq-savant-1.4-free` | `Free usage limit reached`. / Free usage limit reached. |

Остальные модели провайдера `opencode` в этой сессии не проверялись. Наличие в каталоге с ценой 0/0 не гарантирует свободную квоту. / The remaining `opencode` models were not tested in this session. A 0/0 catalog price does not guarantee available quota.

Другие провайдеры (GigaChat, GPT/Codex, OpenRouter, Gemini, Copilot) не настроены и не использовались. / Other providers (GigaChat, GPT/Codex, OpenRouter, Gemini, Copilot) are not configured and were not used.
