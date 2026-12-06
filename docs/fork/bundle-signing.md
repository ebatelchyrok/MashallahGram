# MashallahGram: bundle, подпись, установка (SAM-17)

## Решение владельца (2026-12-04): имя MashallahGram

- Bundle ID: `com.ebatelchyrok.mashallahgram` — записан в
  `build-system/appstore-configuration.json` (единственный Bazel-вход) и
  `Config-Fork.xcconfig` (`APP_NAME=MashallahGram`) для Xcode-пути.
- Иконка: `Telegram/Telegram-iOS/Mashallah.icon/` — копия компоновщика
  `Telegram.icon` (структура/SVG/шейпы нетронуты), фон перекрашен в чёрный
  (брутализм, вариант `minimal_1024.png` — лучше всего читается мелко);
  `composer_icon_folders = ["Mashallah"]` в `Telegram/BUILD`
  (апстрим-файлы не тронуты). Белый вариант — запасным alternate-иконкой
  после первой сборки. Россыпные `IconDefault-*.png` не тронуты —
  проверить на устройстве, что показывает собранный IPA.

## Bundle ID: один вход

- Единственный Bazel-вход: `build-system/appstore-configuration.json`
  (`bundle_id`: сейчас `ph.telegra.Telegraph`).
- Xcode-путь: `Telegram/Telegram-iOS/Config-AppStoreLLC.xcconfig`
  (`APP_BUNDLE_ID`), заготовка форка — `Config-Fork.xcconfig`
  (`APP_BUNDLE_ID=fork.telegram.Fork`, api 8). Имя/ID финальные — за
  владельцем (SAM-19).
- Плисты (`Info.plist`, `InfoBazel.plist`, `NotificationService/Info.plist`)
  используют `$(PRODUCT_BUNDLE_IDENTIFIER)` — менять их вручную не надо.
- Расширения наследуют хост (`Telegram/BUILD`): `.Share`,
  `.NotificationContent`, `.Widget`, `.SiriIntents`, `.BroadcastUpload`,
  `.NotificationService`, `.WidgetRuntime`, `.watchkitapp`; фреймворки с
  суффиксами (`.MtProtoKit`, `.TelegramCore`, ...).

## Что ломается при смене ID

- Новый `group.<id>` контейнер → база пересоздаётся (ресинк);
  новый keychain `<team>.<id>` → повторный логин
  (`BuildConfig.m`: `keychainAccessGroupForBaseAppBundleId`,
  DB-ключ от `rootPath` — у app/service/widget/intents независимо).
- BGTask id: `{id}.refresh/cleanup/upload.*`.
- Официальные entitlement-гейты в `Telegram/BUILD` (voip, carplay, applinks,
  comm-notifications, filtering, signin, apple-pay) — проверки членства по
  bundle id; форку недоступны.

## Подпись без платного аккаунта

- `.entitlements`-файлов приложения в репо нет — entitlements генерируются
  как `plist_fragment` из флагов + ID (`Telegram/BUILD`).
- Free provisioning / SideStore: умирают push, PushKit VoIP, comm/filtering
  уведомлений, applinks, ApplePay, signin, carplay; iCloud/Siri — флагами
  (`enable_siri`, `enable_icloud` в конфиге).
- С одной командой `group.<newid>` + keychain работают сайдлоадом рядом с
  официальным клиентом, с чистыми данными.

## api_id / api_hash

- Пламбинг: JSON конфига → `BuildConfiguration.py` → `variables.bzl`
  (`telegram_api_id`/`hash`) → `-DAPP_CONFIG_API_ID/HASH` → `BuildConfig.m`
  (`_apiId`/`_apiHash`); `bundleData` добавляет bundleId + device_token.
- Решение владельца: официальные `10840` / `33c45224029d59cb3ad0c16134215aeb`,
  уже лежат в секретах репо (`TELEGRAM_API_ID`, `TELEGRAM_API_HASH`).
  Квоты/отзыв ключа — риск владельца, в репо не проверяется.

## Открытые вопросы

- Точный caller `bundleDataWithAppToken` (сетевой путь registerDevice) —
  уточнить при реализации SAM-10.
- Grants free-provisioning для associated-domains/siri — по платформе, не из репо.
