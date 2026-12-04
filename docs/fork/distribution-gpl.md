# MashallahGram: распространение и GPL (SAM-18)

Рекомендация: free/SideStore сайдлоад + свой AltStore-source. TestFlight/
App Store — только при платном Developer (не рекомендуется: официальные
гейты всё равно пустые, а нативный APNs невозможен — см. ниже).

## Каналы

- Основной: SideStore (авто-переподпись, 7 дней) + свой source
  `dist/altstore/apps.json` (файла нет — зелёное поле). Схема AltStore:
  `{identifier, name, apps[]}`, app — `{bundleIdentifier, bundleVersion,
  downloadURL (стабильный https), localizedDescription, subtitle,
  versions[]}`.
- Разрыв сегодня: `sam22-sim.yml` отдаёт IPA 1-дневным артефактом без
  публичного URL. Нужна дистрибутивная lane: `release_arm64` + стабильный
  `downloadURL` (GitHub Release-ассет или статический хостинг) → генерация
  `apps.json`. Хост URL — решение владельца.
- Запасной: прямая установка IPA.

## Подпись: что умирает на free-provisioning (Telegram/BUILD)

- `official_bundle_ids`/`store_bundle_ids` (:479-486): все фрагменты
  завязаны на `ph.telegra.Telegraph` — форку пустые.
- PushKit VoIP + carplay (:499-509), applinks `telegram.me`/`t.me` (:531-540),
  `aps-environment` из конфига (:547-550) — free-профиль push не выдаёт.
- comm/filtering/signin/background-gpu (:564-588) — тоже пустые.
- Переключаемые: Siri/iCloud флагами `enable_siri`/`enable_icloud` (:511-545)
  — единственные доступные форку.
- Итог free/SideStore: нативного пуша и звонков нет (релей Bark,
  token_type 10 + fallback 4), универсальных ссылок нет, ресинк БД +
  релогин при смене ID (чистая параллельная установка).
- Платный аккаунт снимает 7-дневку и даёт aps/siri/icloud на своём ID,
  но официальные гейты и серверный APNs-сертификат остаются недоступны —
  Bark-релей всё равно нужен. $99/год только против фрикции переподписи.

## GPL-чеклист (перед первой публикацией IPA)

1. Опубликовать весь репо форка (патч-слой = состояние репо vs тег
   upstream; реестр — `docs/fork/patch-layer.md`).
2. ДОБАВИТЬ корневой `LICENSE` (файла нет — только строка `README.md:12`
   «publish your code»): скопировать текст версии upstream — версию
   подтвердить по апстриму до копирования.
3. Не трогать `LICENSE`/`COPYING`/`PATENTS` под `third-party/*` и
   `build-system/bazel-rules/*`.
4. `ThirdPartyNotices.txt` (`CompanionRenderer/Resources`, cgltf/MIT и др.)
   остаётся в ресурсах + атрибуция форка.
5. К каждому IPA — тег upstream + список патчей (соответствие исходников).
6. `api_id`/`api_hash` — только секреты, в публичном коде плейсхолдеры.

Открыто: текст версии GPL, хост стабильного `downloadURL`.
