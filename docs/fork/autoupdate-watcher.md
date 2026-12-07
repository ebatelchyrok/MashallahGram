# MashallahGram: автообновление через Actions (SAM-12)

Статус: дизайн, НЕ создавать и НЕ запускать до команды владельца.
Файл вотчера (`upstream-update.yml`) намеренно отсутствует в репо.

## Принцип экономии

- Вотчер — Linux (`ubuntu-latest`), ~1 billed-min/нед. Проверяет
  `git ls-remote --tags upstream` против `versions.json` (app) и
  `docs/fork/last-upstream.txt` (создать при первом апдейте). Совпало — выход.
- Сборка — только существующий `sam22-sim.yml` (`debug_sim_arm64`,
  артефакт, 200–450 billed-min), по одному разу на тег. Релиз —
  `SAM22-release` (ручной, публикует IPA); `build.yml` — deprecated-гард.
- `repository_dispatch` отвергнут: апстрим вебхуков не шлёт.

## Поток (когда владелец разрешит)

1. Триггер: cron `0 6 * * 1` (нед.) + ручной `workflow_dispatch(tag, dry_run)`
   как бесплатный запасной.
2. Ветка `update/<tag>` от тега upstream.
3. Rebase патч-слоя по реестру `docs/fork/patch-layer.md`; конфликты —
   `git diff --name-only --diff-filter=U` + `status --porcelain`.
4. Push ветки.
5. Гейт: вызов sim-билда на `update/<tag>` (`workflow_call`
   в `sam22-sim.yml`, `dispatch` сохранить). Зелёный — bump `versions.json` +
   PR; красный/конфликт — Linear-issue, билда нет.
6. Доставка: `dist/altstore/apps.json` (формат AltStore, совместим с
   SideStore) обновляется после ручного релиза. TestFlight исключён —
   нужен платный Developer (решение SAM-19).

## Секреты и Linear

- Есть: `TELEGRAM_API_ID`/`HASH`. Новые: `LINEAR_API_KEY`, `LINEAR_TEAM_ID`.
- Шаг авто-issue: `curl` GraphQL `issueCreate` на `api.linear.app`,
  заголовок `[auto-rebase] <tag>`, тело — тег, ветка, список конфликтных
  файлов, URL рана, пометка «флаги OFF», лейбл `auto-rebase` (лейбл и
  team/project — ввод владельца).
- Не проверено в репо: URL remote upstream + схема тегов (вотчер считает
  их стандартными), wall-clock `release_arm64` (ограничен только sim-гейт).

## Ручным остаётся

Триггер релиза, подпись, проверка Xcode, разбор конфликта, merge PR,
решение о публикации.
