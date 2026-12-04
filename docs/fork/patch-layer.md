# MashallahGram: патч-слой (SAM-11)

Принцип: upstream — неприкосновенная база. Все изменения форка — отдельные
модули + точечные хуки с feature flags. Rebase на новый тег upstream должен
занимать часы, а упавший патч отключаться флагом, а не ломать сборку.

## Новые модули форка (образец: `SettingsModel`)

- `submodules/TelegramUI/Components/Settings/SettingsModel/BUILD` —
  `swift_library`, `glob Sources/**`, только Foundation, public. Шаблон для
  нового sibling-модуля: свой `BUILD` + потребитель добавляет
  `//submodules/<Name>:<Name>` в deps (см. `submodules/TelegramCore/BUILD`).
- Кандидаты: `MashallahFeatures` (флаги + реестр), `MashallahPush`
  (Web Push token_type=10/4, см. [push-bark-worker](push-bark-worker.md)),
  `MashallahM3` (токены Material 3).

## Точки встраивания (проверены чтением файлов)

| Фича | Файл | Хук |
|---|---|---|
| Секция настроек форка | `TelegramUI/.../PeerInfoScreen/Sources/PeerInfoSettingsItems.swift:19-42,369-375` | добавить case в `SettingsSection`, заполнить rows; пустые секции рендер пропускает сам. Зеркало: `Settings/SettingsModel/Sources/SettingsRows.swift:177-251` |
| Feature flags | `TelegramUIPreferences/Sources/ExperimentalSettings.swift` | `struct ExperimentalSettings` + `updateExperimentalSettingsInteractively` — образец флага на фичу (ghost, anti-delete, M3) |
| M3-токены | `TelegramPresentationData/Sources/PresentationData.swift` + `MakePresentationTheme.swift` | токены цеплять к `PresentationTheme`, деривацию — во фабрики `makePresentationTheme`, не в UI-коллсайты |
| registerDevice (пуши) | `TelegramCore/.../AccountData/RegisterNotificationToken.swift` (`_internal_registerNotificationToken`) | добавить ветку `.webPush` → token_type=10, fallback `.simplePush` → 4. Сегодня маппятся только 1 (.aps) и 9 (.voip) |
| Ghost typing | `TelegramCore/Sources/State/ManagedLocalInputActivities.swift:144` (`requestActivity` → `setTyping`/`setEncryptedTyping`) | гейт флагом |
| Ghost online | `TelegramCore/Sources/State/ManagedAccountPresence.swift:45` (`updatePresence`, `boolFalse`/`boolTrue`) | гейт флагом |
| Ghost read | `TelegramCore/Sources/State/SynchronizePeerReadState.swift` (`readHistory`/`channels.readHistory`/`readEncryptedHistory`) | гейт флагом |
| Anti-delete (local) | `TelegramEngine/Messages/DeleteMessages.swift:42` (`_internal_deleteMessages` → `transaction.deleteMessages`) | сохранять копию до удаления |
| Anti-edit (outgoing) | `TelegramCore/Sources/PendingMessages/RequestEditMessage.swift` | версионировать правки |
| Anti-delete/edit (inbound) | `TelegramCore/Sources/State/UpdateGroup.swift:82` (`apiUpdatePtsRange`: `updateDeleteMessages`, `updateEditMessage`) | перехват входящих апдейтов |

## Реестр патчей

Каждый хук: файл → символ → владелец-фича → флаг. Вести в этом файле
таблицей выше. Правило: флаг по умолчанию OFF, пока фича не прошла ручную
проверку на симуляторе после rebase.

## Открытые вопросы

- `bundleDataWithAppToken` (сетевой вызов registerDevice) точечным поиском
  не найден — уточнить при первой реализации SAM-10.
- Точный формат реестра (yaml в `docs/fork/` vs кодогенерация) — решить
  перед первым патчем.
