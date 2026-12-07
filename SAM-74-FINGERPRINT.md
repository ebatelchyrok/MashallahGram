# SAM-74 — fingerprint initConnection: форк vs официальный Telegram iOS

Метод: только чтение дерева (shell в сессии недоступен) + сверка с upstream master
через raw GitHub (master на 2026-12-07) и каталогом opentele2. Живых sendCode агент
не слал (запрет задачи). Пара не тронута: api_id/hash идут из секретов CI
(`BuildConfig.m:134-135` ← `-DAPP_CONFIG_API_ID/HASH` ← `BuildConfig/BUILD:24-25`).
Дерево аудита — dev-ветка (PR #17); единственное известное отличие master —
bundle_id релизного конфига (см. п.5.2, факт владельца по HEAD 0ba5465), код
fingerprint общий.

## 1. Фактический fingerprint форка (что уходит в initConnection)

Сборка: `MTApiEnvironment(deviceModelName: nil)` → все поля с реального устройства,
`Network.swift:575-587`. Сериализация в байты — `MTRequestMessageService.m:455-490`
(`invokeWithLayer` + `initConnection#c1cd5ea9`, flags: bit0 proxy / bit1 params).
Rust-движок строит то же самое поле-в-поле: `RustNetworkSession.swift:1973-1994`.

| Поле initConnection | Значение у форка | Где формируется |
|---|---|---|
| `api_id` | 10840 (секреты CI; в дефолтном `appstore-configuration.json` лежит 8 — релизный SAM22 собирается с секретами) | `AppDelegate.swift:573-574,590-592` |
| `device_model` | Человекочитаемое имя с устройства (`iPhone 16 Pro`, `iPhone 17 Pro Max`…; таблица до `iPhone19,x`) — `deviceModelName: nil` везде (`AppDelegate.swift:681`, NotificationService, Share, ShareExtension) | `MTApiEnvironment.m:379-419` (`platformString`), таблица `:449-800` |
| `system_version` | `UIDevice.systemVersion` реального устройства | `MTApiEnvironment.m:390` |
| `app_version` | `"CFBundleShortVersionString (CFBundleVersion)"`, значение форка: маркетинг `13.5` (`versions.json:2`) + buildNumber сборки | `MTApiEnvironment.m:405-406`; версия: `AppDelegate.swift:560` |
| `system_lang_code` | Первый язык из настроек устройства | `MTApiEnvironment.m:408` |
| `lang_pack` | `"ios"` (захардкожено, не `"ios"` из конфига — литерал) | `MTApiEnvironment.m:412`, `languagesCategory = "ios"` (`AppDelegate.swift:575`) |
| `lang_code` | Язык устройства (`languageCode ?? "en"`) | `Network.swift:581` |
| `layer` | **236** | `Serialization.swift:273-274` → `Network.swift:579` |
| `proxy` | Нет (только если задан `proxySettings.effectiveActiveServer`) | `Network.swift:583-585`, `MTRequestMessageService.m:460-462,478-482` |
| `params` (systemCode) | JSON из `bundleData`: **`bundleId` = runtime-идентификатор установленного приложения** (в релизе master — форковый `com.ebatelchyrok.mashallahgram`, см. п.5.2; в dev-дереве конфиг даёт `ph.telegra.Telegraph`), `device_token*` (когда есть APNs-токен), `tz_offset` | `AppDelegate.swift:562,569` → `BuildConfig.m:139-141,146-166` → `Network.swift:592-605` → `MTRequestMessageService.m:463-465,484-486` |

## 2. codeSettings в auth.sendCode (что реально шлётся)

`Authorization.swift:175-188`: всегда `flags = bit5 allowMissedCall + bit6 tokens`
(`logoutTokens` из iCloud-токенов `T_SLTokens`); `bit7 token + bit8 appSandbox` только
когда есть APNs-конфигурация. `allow_flashcall / allow_app_hash / allow_firebase` —
НЕ ставятся. Схема: `swift_scheme.tl:1321`
(`allow_flashcall:0, allow_app_hash:4, allow_missed_call:5, allow_firebase:7…`).
Запрос идёт с `automaticFloodWait: false` (`Authorization.swift:195`).

## 3. Последовательность запросов экрана входа до sendCode

1. Открытие экрана: `help.getCountriesList(langCode: nil)` —
   `AuthorizationSequencePhoneEntryController.swift:193-198` (через
   `AuthorizationSequenceCountrySelectionController.swift:80-81`).
2. Открытие экрана: `auth.initPasskeyLogin(apiId, apiHash)` —
   `AuthorizationSequencePhoneEntryController.swift:203,223`
   (`loadAndPresentPasskey(force: false)` во `viewDidLoad`, запрос глотает ошибку в `nil`:
   `Account.swift:647-652`).
3. Тап «далее»: один `auth.sendCode` — `AuthorizationSequenceController.swift:261-282`,
   дабл-тапы отсечены (`:265`, SAM-72-блок `:269`), FLOOD-сырец в лог/UI/Copy (`:303-308`).

## 4. Сравнение с официальным клиентом — расхождений в коде НЕТ

Проверенные побайтово идентичными с upstream master места (строки совпадают 1-в-1):

| Место | Форк | Upstream master |
|---|---|---|
| Сборка окружения | `Network.swift:575-581` | `TelegramCore/Sources/Network/Network.swift:575-581` — идентично |
| Все поля initConnection | `MTApiEnvironment.m:379-423` | `MtProtoKit/Sources/MTApiEnvironment.m:379-423` — идентично (формат `appVersion`, `langPack @"ios"`) |
| Таблица устройств (до iPhone19,x) | `MTApiEnvironment.m:449-800` | идентична, включая `iPhone18,x/19,x` |
| Сериализация initConnection | `MTRequestMessageService.m:455-490` | (код движка общий, формат задан схемой `swift_scheme.tl:2467`) |
| Флаги sendCode | `Authorization.swift:175-188` | `Authorization.swift:175-188` — идентично |
| `currentLayer() = 236` | `Serialization.swift:273-274` | `State/Serialization.swift:273-274` — `return 236` |
| Prefetch стран + passkey до sendCode | `PhoneEntryController.swift:193-198,203,223` | `AuthorizationUI/...PhoneEntryController.swift:194,203,223` — идентично, т.е. `initPasskeyLogin` до `sendCode` шлёт и официальный клиент |

Каталог opentele2 (профиль официального iOS): api_id 10840 + production-хэш пары
владельца (значение — в секретах CI, здесь не приводится), `device_model` вида
`iPhone 13 Pro Max` (тот же человекочитаемый формат, что `platformString`),
`lang_pack "ios"`, `system_version` = версия iOS, `app_version` = маркетинговая
версия официального релиза.

## 5. Вывод: что реально отличает форк (доказано, не предположения)

Код fingerprint — чистый upstream, править нечего (любая «правка» была бы
расхождением с официальным клиентом, а не сближением). Остаются только значения,
которые честно отличаются и неустранимы без подлога:

1. **`app_version` = `13.5 (<build>)`** против маркетинговой версии официального
   релиза того же периода. Выравнивание нумерации — решение владельца на релизе,
   не правка кода (подмена версии под официальную ломала бы честность поля и
   рискует `UPDATE_APP_TO_LOGIN`).
2. **`params.bundleId` релизной сборки = `com.ebatelchyrok.mashallahgram`**
   (форковый бандл; факт владельца по master HEAD 0ba5465 — той сборке, на которой
   пойман FLOOD_WAIT) против официального bundle id. Механизм: `bundleId` в
   `bundleData` — это runtime-идентификатор установленного приложения
   (`AppDelegate.swift:562,569` → `BuildConfig.m:139-141`), а не константа из
   конфига; значение dev-ветки `ph.telegra.Telegraph`
   (`appstore-configuration.json:2` этого дерева) к релизу отношения не имеет —
   в сборке SAM22 уходит именно форковый id. Подменить нельзя: тот же `bundleData`
   используется для `registerDevice`/пушей; чужой bundle id сломает пуши и будет
   подлогом.
3. Сам факт: **официальный ключ 10840 используется из неофициального бандла**.
   Сервер это видит (ключ + `app_version` + `bundleId` из пп. 1–2). Ошибка при этом
   НЕ `API_ID_PUBLISHED_FLOOD`/`API_ID_INVALID` — ключ валиден и не отозван, режется
   именно связка/номер (`FLOOD_WAIT_3600` на первой попытке за день, 06:14).

Диагностика SAM-53/72 (raw error + Copy) не тронута:
`AuthorizationSequenceController.swift:31-53,101-115,261-310,749-785`.

## 6. Варианты владельцу

- A. Принять как есть: живая проверка после FLOOD покажет, пропускает ли сервер
  связку со второй попытки; сырец уже пишется в UI/Copy.
- B. Завести свою пару с my.telegram.org (отклонено решением владельца 2026-12-07,
  но это единственный клиентский способ убрать сигнал «официальный ключ из чужого
  бандла»).
- C. Держать `app_version`/`build` форка в ногу с официальными релизами (процесс,
  не код) — убирает один из двух честных сигналов, пуши и честность полей целы.
