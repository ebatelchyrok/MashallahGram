# MashallahGram: Dev/RE QoL (SAM-16)

Дизайн-уровень, код не тронут. Все пункты — отдельные sub-issues со своим
флагом (`SAM*Enabled`). Открытые вопросы внизу.

## Dev-панель по лонг-тапу (`SAMDevPanelEnabled`)

- Флаги действий: `AccountContext/.../AccountContext.swift`
  `ChatAvailableMessageActionOptions` (OptionSet) + `ChatAvailableMessageActions`
  — хук новой опции.
- Меню: `TelegramUI/.../ChatInterfaceStateContextMenus.swift`
  (`contextMenuForChatPresentationInterfaceState`,
  `chatAvailableMessageActionsImpl`) — билдер получает `EngineRawMessage[]`,
  добавить ряд Dev.
- Данные в контексте (`TelegramEngine/Messages/Message.swift EngineMessage`):
  peer/message ID, точная дата, автор, forwardInfo, теги.
- Файл: `SyncCore_CloudFileMediaResource.swift`
  (`datacenterId`/`fileId`/`accessHash` — DC);
  `SyncCore_TelegramMediaFile.swift` (`mimeType`/`size`, хэша содержимого
  НЕТ — дедуплика только локальным хэшированием).
- История правок — переиспользовать снапшоты SAM-14
  (`docs/fork/ayugram-features.md`).

## Grep-поиск (`SAMGrepSearchEnabled`)

- Пламбинг: `TelegramEngine/Messages/SearchMessages.swift`
  (`SearchMessagesLocation` `.general`/`.peer`, tags/minDate/maxDate/fromId +
  `searchMessages`) — слот regex/расширения/упоминаний/кода/ссылок.
- Глобалка: `ChatListSearchListPaneNode.swift`
  (`ChatListSearchOptions` peer/date/folder/topicIcon) — sender/date есть,
  file-ext/mentions/code — новые поля.
- Вкладки типов: `ChatListSearchPaneContainerNode.swift`
  (`ChatListSearchPaneKey` .media/.links/.files/.music/.voice/...) — дом
  фильтра по расширению.
- Чипы: `.../ChatListSearchFiltersContainerNode/...` (кейсы `.peer`/`.date`) —
  точка расширения UI.
- Открыто: проводка запроса внутричатового поиска
  (`ChatHistorySearchContainerNode` прослежен не полностью).

## Просмотрщики (`SAMFilePreviewEnabled`, `SAMSyntaxHighlightEnabled`)

- Хост: `InstantPageUI/.../InstantPageControllerNode.swift` — путь превью.
- Текст: `TextProcessingScreen/.../TextProcessingTextComponent.swift`
  (plain/rich); diff версий — переиспользовать rich-backend.
- Подсветки НЕТ: `RichTextEditor/.../Canvas/CodeBlockBox.swift` — plain
  monospace; хайлайтер добавлять новый, переиспользовать нечего.

## Авто-правила файлов (`SAMFileAutoRulesEnabled`)

- Хук экспорта: `TelegramUI/.../SaveMediaToFiles.swift`
  `saveMediaToFiles(context:fileReference:present:)` через `fetchMediaData`.
- Хранилище правил: рядом с
  `SettingsUI/.../DataAndStorageSettingsController.swift`
  (`automaticMediaDownloadSettings`) + per-chat переопределения.
- Дедуплика по хэшу — новый локальный проход (хука нет, см. выше).

## Закладки (`SAMBookmarksEnabled`)

- Бэкенд: `TelegramEngineMessages.swift` (`savedMessagesPeerListHead`,
  `SavedMessageTags`) — saved-индекс + теги.
- Напоминания: рычаг — отложенная отправка
  (`ScheduledMessages.swift`: `sendScheduledMessageNowInteractively`),
  локальный баннер — `SharedNotificationManager`.
- Открыто: точный enqueue `UNNotificationRequest` (init менеджера виден,
  метод — нет).

## Умные уведомления (`SAMSmartNotifsEnabled`, `SAMKeywordAlertsEnabled`)

- Пайплайн: `TelegramUI/.../SharedNotificationManager.swift` — хук
  keyword/dedupe-проверок.
- Замьюченные: `ChangePeerNotificationSettings.swift`
  (`_internal_togglePeerMuted` + `muteState`) + `PeersData.swift`
  (per-peer/thread/global настройки) — детект для обхода алертами.
- Дедуп кросс-канальных постов: ключ `(peerId, messageId)` — здесь или в
  Worker (`workers/push-relay/worker.js`, поле `group` уже есть).
