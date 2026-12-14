# MashallahGram: CI/CD для проверки на устройстве

## Поток

1. Агент открывает PR в `dev`: быстрый контур `pr-fast` (ubuntu, минуты) —
   конфиги, patch-layer, pins-lint.
2. После мержа (push в `dev`/`master`) запускается `auto-device`:
   device-IPA (`debug_arm64`, bundle `com.ebatelchyrok.mashallahgram`) →
   скользящий pre-release `latest-dev` / `latest-master`.
3. Страница релиза стабильна:
   `https://github.com/ebatelchyrok/MashallahGram/releases/tag/latest-dev`
   (в приватном репо нужна авторизация GitHub; для SideStore-source нужен
   публичный репо или свой хостинг).
4. Новый push отменяет недособранный прогон той же ветки.
5. Ручные `SAM22-release` (версионный релиз) и `SAM22-sim` не тронуты.

## API id / hash

Берутся только из секретов репозитория `TELEGRAM_API_ID` и
`TELEGRAM_API_HASH` (Settings → Secrets and variables → Actions) и
подставляются `jq` в `/tmp/mashallah-config.json` на раннере. Нет секретов —
macOS-лейн пропускается (зелёный скип, не красный).

## Стоимость и надёжность

- macOS биллится x10; холодная сборка ~500–700 расчётных минут, тёплая
  (~35 мин) — кэш Bazel по SHA с fallback на предыдущий.
- Хост-тесты M3/Gates идут первыми (fail fast) до дорогой сборки.

## Сборка на каждый push

`auto-device` запускается на КАЖДЫЙ push в `dev` и `master` без фильтров по
путям (правки workflow и доков тоже). Ручной запуск (`workflow_dispatch`)
работает после попадания файла в `master` (GitHub регистрирует dispatch и
cron только для ветки по умолчанию).

## Устойчивость к обновлениям апстрима

1. Код форка живёт в отдельных модулях (`MashallahGates`, `MashallahM3`,
   файлы с `Mashallah` в имени); в апстримных файлах — только тонкие хуки за
   флагами (OFF = поведение апстрима).
2. `tools/hook-registry.txt` перечисляет все апстримные файлы с хуками
   (`tools/check-hooks.py`, джоба `hook-registry` в `pr-fast`). Новый
   незарегистрированный хук или хук, пропавший при слиянии, роняют PR.
   Обновить реестр: `python3 tools/check-hooks.py --write`.
3. `upstream-sync` (понедельник 06:00 UTC + вручную): сливает свежий тег
   `release-*` Telegram-iOS в `upstream/<тег>` от `dev`, прогоняет проверку
   реестра и открывает черновой PR. Конфликт — issue со списком файлов, `dev`
   не трогается. После мержа `auto-device` собирает IPA. Первый запуск лучше
   дать вручную с нужным тегом; текущий тег пишется в
   `docs/fork/last-upstream.txt`.
4. Необязательный секрет `SYNC_PAT`: без него PR от встроенного токена не
   запускает чеки (ограничение GitHub).
