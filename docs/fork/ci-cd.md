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
