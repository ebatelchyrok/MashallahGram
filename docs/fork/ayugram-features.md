# MashallahGram: фичи AyuGram (SAM-14)

Дизайн-уровень, код не тронут. Общее ограничение: `RecentlyDeletedMessages`
и `RecentlyEditedMessages` — in-memory, пустые при запуске, поэтому
anti-delete/anti-edit работают только для чатов, увиденных с момента установки
форка. Платный серверный stealth (`applyStoriesStealthMode`) для ghost
не использовать — ghost только клиентскими гейтами.

## Ghost Mode — 4 гейта (все с флагом)

1. **Read-receipts**: `TelegramCore/.../State/SynchronizePeerReadState.swift`
   `pushPeerReadState:284` — пропустить `messages`/`channels.readHistory` +
   `readEncryptedHistory`.
2. **Online**: `TelegramCore/.../State/ManagedAccountPresence.swift`
   `updatePresence:45` — пропустить `account.updateStatus` offline false/true
   (30s heartbeat).
3. **«Печатает…»**: `TelegramCore/.../State/ManagedLocalInputActivities.swift`
   `requestActivity:144` — пропустить `messages.setTyping`/`setEncryptedTyping`.
4. **Сторис**: `TelegramCore/.../TelegramEngine/Messages/Stories.swift`
   `_internal_markStoryAsSeen:2110` (pinned → `incrementStoryViews`, иначе
   enqueue + maxReadId), оп-лог
   `SynchronizeViewStoriesOperation.swift:24`,
   `ManagedSynchronizeViewStoriesOperations.swift pushStoriesAreSeen:135`
   (`stories.readStories`) — пропустить.

## Anti-delete

- Inbound: `State/UpdateGroup.swift:82` (`apiUpdatePtsRange` — только порядок),
  хук в `UpdateInterpreter+Messages.swift applyDeleteMessages:19` — до
  `deleteMessagesWithGlobalIds`.
- Хранилище: `Postbox.swift deleteMessagesWithGlobalIds:281` уже пишет
  `RecentlyDeleted` + гард `wasMessageDeletedRecently:296`.
- Дизайн: копия до удаления; пометка «удалено» без новой таблицы — через
  local-tag (`Postbox.swift getMessageIdsWithLocalTag:266`); рендер —
  `MessageHistoryView.swift MessageHistoryView:1287` / `ChatHistoryEntry`.
- Открыто: точный узел бейджа от `ChatHistoryEntry` до message node.

## Anti-edit

- Inbound: `UpdateInterpreter+Messages.swift applyEditMessage:31`
  (`StoreMessage` → `editMessage`) — снапшот версии здесь; гонка fetch
  закрыта в `StateReplay+Messages.swift applyEditMessage:363`
  (`transaction.updateMessage` + `recordMessageEdit`).
- In-memory `RecentlyEditedMessages.swift add:47` держит только последнюю
  правку — истории версий нужна персистентная таблица по `MessageId`
  (слой — `MessageHistoryTable.swift updateMessage:695`).
- Outgoing: `PendingMessages/RequestEditMessage.swift:53`,
  API `messages.editMessage:229`.

## Локальный premium-косметик

- Дом: `MakePresentationTheme.swift makeDefaultPresentationTheme:35` +
  `PresentationData.swift presentationData:224` — чисто клиентское, безопасно.
- Никогда не подделывать `TelegramUser.swift isPremium` (строки 95/242/361,
  серверный парсинг); emoji-ряды в настройках гейтятся им — не трогать.
- Тогглы — в `SettingsRows.swift` / `PeerInfoSettingsItems.swift`,
  флаги — в `ExperimentalSettings.swift` (пустая Codable-структура, дом флагов).
- Открыто: файлы иконок-паков/переключателя шрифтов (подтверждён только путь тем).

## Sub-issues (после Этапа 0)

SAM-14.1 ghost, SAM-14.2 anti-delete, SAM-14.3 anti-edit, SAM-14.4 локальный
косметик — каждый со своим флагом, acceptance — ручная проверка на симуляторе.

## Реализовано (флаги OFF, сборка не проверена — нужен симулятор)

- SAM-14.1: 5 гейтов (`SynchronizePeerReadState`, `ManagedAccountPresence`,
  `ManagedLocalInputActivities`, `markStoryAsSeen` + `pushStoriesAreSeen`),
  флаг `ghostMode` (`MashallahGates`, латч из `ExperimentalUISettings.mashallah`).
- SAM-14.2: `MashallahDeletedSnapshots` (in-memory, expiry 1 ч, cap 1000) +
  хук в `_internal_deleteMessages`; рендер-бейдж — фаза 2.
- SAM-14.3: `RecentlyEditedMessages` хранит версии (`recordVersion`,
  последние 5, `versions(of:)`); запись из StateReplay — фаза 2 (нужен
  компилятор: `previousMessage` там rendered `Message`, стор хранит `StoreMessage`).
- SAM-14.4: точка — `makeDefaultPresentationTheme` + M3-хук; тумблер —
  `Mashallah: M3 theme` в Debug-настройках.
- Тумблеры всех флагов: Debug-настройки, `Mashallah: ...` ряды (id 124–130).
