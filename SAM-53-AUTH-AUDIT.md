# SAM-53 — аудит auth-пути, шаг 2 (статика, без сборки)

Метод: только чтение дерева. Полный построчный форк-дифф против upstream и живой
прогон требуют git/device-сборки — shell в этой сессии недоступен, это ограничение
зафиксировано в финальном отчёте. Живой захват сырой ошибки — за device-прогоном CI.

## 1. Один тап = один auth.sendCode

- `loginWithNumber` → `sendAuthorizationCode`, единственный вызов
  `Api.functions.auth.sendCode` в логин-флоу:
  `submodules/TelegramCore/Sources/Authorization.swift:188`.
- Вызов идёт с `automaticFloodWait: false`. Политика
  `networkRequestErrorPolicy` (`submodules/TelegramCore/Sources/Network/Network.swift:1614-1621`):
  при `floodWaitSeconds > 0 && !automaticFloodWait` возвращает `false` — без
  авторетрая и без продолжения. Повторная отправка есть только при `*_MIGRATE_*`
  (переключение DC, `Authorization.swift:200-229`) — штатное поведение.
- Двойные тапы отсечены: `guard let controller, !controller.inProgress` в
  `loginWithNumber` (`submodules/AuthorizationUI/Sources/AuthorizationSequenceController.swift:228`)
  и в `requestNextOption` (`:714`).

## 2. Точки auth.resendCode

- Логин-флоу: `internalResendAuthorizationCode` (`Authorization.swift:417`) и
  `resendAuthorizationCode` (`Authorization.swift:548`, только при `nextType != nil`).
- Остальные `resendCode` — чужие флоу, вход не затрагивают:
  `submodules/TelegramCore/Sources/TelegramEngine/Auth/CancelAccountReset.swift:45`,
  `submodules/TelegramCore/Sources/TelegramEngine/AccountData/ChangeAccountPhoneNumber.swift:132`.

## 3. Wiring initConnection / ApiEnvironment

- `MTApiEnvironment` собирается в `Network.swift:575-587` из
  `NetworkInitializationArguments`: `apiId`/`apiHash` из `BuildConfig`
  (`submodules/TelegramUI/Sources/AppDelegate.swift:573-574`), `deviceModelName: nil`
  (`AppDelegate.swift:681`; так же `nil` в NotificationService, Share и ShareExtension),
  `languagesCategory = "ios"`, прокси только из `proxySettings`.
- Литерала `initConnection` в `submodules/MtProtoKit` нет — параметры уходят через
  `MTApiEnvironment`. Байтовое сравнение initConnection с upstream — только на device.

## 4. Ghost-патчи в unauthorized-флоу

- Поиск `ghost` (case-insensitive) по `Sources` app-модулей: только ghost-tail
  sync-логики (`State/FetchChatList.swift`, `State/Holes.swift` и др.) — к auth-флоу
  отношения не имеют. Хуков в unauthorized-пути не найдено.

## 5. Диагностика шага 1 (что уже в коде)

- Raw-ошибка пишется в лог устройства с явными `code/description` через
  `sam53AuthCodeErrorLog` (`AuthorizationSequenceController.swift:34-53`), обе точки:
  `auth.sendCode` (`:260`) и `auth.resendCode` (`:725`).
- `limitExceeded.info` non-optional (`Authorization.swift:10`) — nil-ветки нет.

## Вывод

Клиентских причин дублирования `sendCode` в статике не найдено. Следующий шаг —
device-сборка CI: первая попытка входа + строка `[SAM-53] auth.sendCode raw error
code=<код> description=<текст>` из лога устройства.
